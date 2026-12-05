import { lazy, Suspense, useCallback, useEffect, useRef, useState, type FormEvent, type SyntheticEvent } from 'react'
import { LiveVideoPlayer, LiveVideoSkin, Video } from '@videojs/react/live-video'
import type { HlsJsAdapter } from '@videojs/hlsjs-video'
import { formatTime, readMediaDiagnostics } from './mediaDiagnostics'
import { connectWhep, parseIceServersJson, validateHttpUrl } from './whep'
import './App.css'
import '@videojs/react/live-video/skin.css'

const HlsJsVideo = lazy(async () => {
  const module = await import('@videojs/react/media/hlsjs-video')
  return { default: module.HlsJsVideo }
})

type Protocol = 'hls' | 'whep'
type PlaybackPreference = 'auto' | 'native' | 'mse'
type PlayerStatus = 'idle' | 'connecting' | 'loading' | 'ready' | 'live' | 'buffering' | 'error'

const statusLabels: Record<PlayerStatus, string> = {
  idle: 'Ready to connect',
  connecting: 'Connecting',
  loading: 'Loading stream',
  ready: 'Ready',
  live: 'Live',
  buffering: 'Buffering',
  error: 'Connection error',
}

function WhepMedia({
  endpoint,
  iceServers,
  enabled,
  onVideoElement,
  onMediaUpdate,
  onStatus,
  onError,
}: {
  endpoint: string
  iceServers: RTCIceServer[]
  enabled: boolean
  onVideoElement: (element: HTMLVideoElement | null) => void
  onMediaUpdate: (element: HTMLVideoElement) => void
  onStatus: (status: PlayerStatus) => void
  onError: (message: string) => void
}) {
  const videoRef = useRef<HTMLVideoElement | null>(null)

  const setVideoRef = useCallback((element: HTMLVideoElement | null) => {
    videoRef.current = element
    onVideoElement(element)
  }, [onVideoElement])

  useEffect(() => {
    if (!enabled) return undefined

    const controller = new AbortController()
    let disposed = false
    let session: Awaited<ReturnType<typeof connectWhep>> | undefined
    const video = videoRef.current

    if (!video) {
      onError('The video element is not ready. Try connecting again.')
      onStatus('error')
      return undefined
    }

    onStatus('connecting')

    void connectWhep(endpoint, video, iceServers, controller.signal)
      .then((connectedSession) => {
        if (disposed) {
          return connectedSession.close().catch((error: unknown) => {
            onError(`WHEP session cleanup failed: ${errorMessage(error)}`)
          })
        }

        session = connectedSession
        const updateConnectionState = () => {
          const state = connectedSession.peerConnection.connectionState
          if (state === 'connected') onStatus('live')
          else if (state === 'failed') {
            onStatus('error')
            onError('WebRTC connection failed. Check the SRS candidate address, UDP reachability, and ICE configuration.')
          } else if (state === 'disconnected') onStatus('buffering')
          else if (state !== 'closed') onStatus('connecting')
        }
        connectedSession.peerConnection.addEventListener('connectionstatechange', updateConnectionState)
        updateConnectionState()
      })
      .catch((error: unknown) => {
        if (disposed || controller.signal.aborted) return
        onStatus('error')
        onError(`WHEP connection failed: ${errorMessage(error)}`)
      })

    return () => {
      disposed = true
      controller.abort()
      if (session) {
        void session.close().catch((error: unknown) => {
          onError(`WHEP session cleanup failed: ${errorMessage(error)}`)
        })
      }
    }
  }, [endpoint, iceServers, enabled, onError, onStatus])

  return (
    <Video
      ref={setVideoRef}
      className="media-video"
      autoPlay
      muted
      playsInline
      preload="none"
      onLoadStart={() => onStatus('loading')}
      onLoadedMetadata={(event) => {
        onStatus('ready')
        onMediaUpdate(event.currentTarget)
      }}
      onCanPlay={(event) => {
        onStatus('ready')
        onMediaUpdate(event.currentTarget)
      }}
      onPlaying={(event) => {
        onStatus('live')
        onMediaUpdate(event.currentTarget)
      }}
      onTimeUpdate={(event) => onMediaUpdate(event.currentTarget)}
      onWaiting={() => onStatus('buffering')}
      onError={(event) => {
        onStatus('error')
        onError(event.currentTarget.error?.message || 'The browser could not play this WebRTC stream.')
      }}
    />
  )
}

function errorMessage(error: unknown): string {
  return error instanceof Error ? error.message : 'Unknown error'
}

function App() {
  const [protocol, setProtocol] = useState<Protocol>('hls')
  const [hlsUrl, setHlsUrl] = useState('')
  const [whepUrl, setWhepUrl] = useState('')
  const [iceServersInput, setIceServersInput] = useState('')
  const [playbackPreference, setPlaybackPreference] = useState<PlaybackPreference>('auto')
  const [active, setActive] = useState(false)
  const [status, setStatus] = useState<PlayerStatus>('idle')
  const [error, setError] = useState('')
  const [iceServers, setIceServers] = useState<RTCIceServer[]>([])
  const [diagnostics, setDiagnostics] = useState(() => readMediaDiagnostics(null))
  const videoRef = useRef<HTMLVideoElement | null>(null)
  const hlsAdapterRef = useRef<HlsJsAdapter | null>(null)

  const refreshDiagnostics = useCallback((element = videoRef.current) => {
    setDiagnostics(readMediaDiagnostics(
      element,
      hlsAdapterRef.current?.engineName ?? (protocol === 'whep' ? 'WebRTC' : 'N/A'),
    ))
  }, [protocol])

  const handleVideoElement = useCallback((element: HTMLVideoElement | null) => {
    videoRef.current = element
    refreshDiagnostics(element)
  }, [refreshDiagnostics])

  const handleConnect = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    setError('')
    try {
      if (protocol === 'hls') {
        setHlsUrl(validateHttpUrl(hlsUrl))
      } else {
        setWhepUrl(validateHttpUrl(whepUrl))
        setIceServers(parseIceServersJson(iceServersInput))
      }
      setActive(true)
      setStatus(protocol === 'whep' ? 'connecting' : 'loading')
    } catch (caught) {
      setStatus('error')
      setError(errorMessage(caught))
    }
  }

  const handleDisconnect = () => {
    setActive(false)
    setStatus('idle')
    setError('')
    hlsAdapterRef.current = null
    refreshDiagnostics(null)
  }

  const handleProtocolChange = (nextProtocol: Protocol) => {
    if (nextProtocol === protocol) return
    handleDisconnect()
    setProtocol(nextProtocol)
  }

  const handleMediaError = (event: SyntheticEvent<HTMLVideoElement>) => {
    setStatus('error')
    setError(
      event.currentTarget.error?.message
      || 'Playback failed. Check the stream URL, server CORS policy, and browser media/network diagnostics.',
    )
  }

  return (
    <main className="app-shell">
      <header className="topbar">
        <a className="brand" href="/" aria-label="MediaPipelineLayer Player home">
          <span className="brand-mark">M</span>
          <span>MEDIAPIPELINE<span className="brand-light"> / PLAYER</span></span>
        </a>
        <div className="topbar-meta">
          <span className="lab-tag">MPL-LAB-002</span>
          <span className={`connection-pill connection-pill--${status}`}>
            <span className="status-dot" />
            {statusLabels[status]}
          </span>
        </div>
      </header>

      <section className="workspace">
        <div className="page-heading">
          <div>
            <p className="eyebrow">STREAM PLAYBACK WORKSPACE</p>
            <h1>Player <span>Video.js</span></h1>
            <p className="heading-copy">A reusable player for HLS and SRS WebRTC playback.</p>
          </div>
          <span className="version-chip">Video.js 10.8.0</span>
        </div>

        <div className="player-layout">
          <aside className="source-panel" aria-label="Stream configuration">
            <div className="panel-title">
              <span className="step-number">01</span>
              <div>
                <h2>Stream source</h2>
                <p>Choose a protocol and configure the endpoint.</p>
              </div>
            </div>

            <div className="protocol-tabs" role="tablist" aria-label="Streaming protocol">
              <button
                type="button"
                role="tab"
                aria-selected={protocol === 'hls'}
                className={protocol === 'hls' ? 'protocol-tab is-active' : 'protocol-tab'}
                onClick={() => handleProtocolChange('hls')}
                disabled={active}
              >
                <span className="protocol-icon">H</span>
                HLS
              </button>
              <button
                type="button"
                role="tab"
                aria-selected={protocol === 'whep'}
                className={protocol === 'whep' ? 'protocol-tab is-active' : 'protocol-tab'}
                onClick={() => handleProtocolChange('whep')}
                disabled={active}
              >
                <span className="protocol-icon protocol-icon--webrtc">W</span>
                WHEP
              </button>
            </div>

            <form className="source-form" onSubmit={handleConnect}>
              {protocol === 'hls' ? (
                <>
                  <label htmlFor="hls-url">HLS playlist URL</label>
                  <input
                    id="hls-url"
                    type="url"
                    inputMode="url"
                    placeholder="https://media.example.com/live/index.m3u8"
                    value={hlsUrl}
                    onChange={(event) => setHlsUrl(event.target.value)}
                    disabled={active}
                    required
                  />
                  <label htmlFor="playback-preference">Playback engine</label>
                  <select
                    id="playback-preference"
                    value={playbackPreference}
                    onChange={(event) => {
                      const value = event.currentTarget.value
                      if (value === 'auto' || value === 'native' || value === 'mse') {
                        setPlaybackPreference(value)
                      }
                    }}
                    disabled={active}
                  >
                    <option value="auto">Automatic (browser / hls.js)</option>
                    <option value="native">Prefer native HLS</option>
                    <option value="mse">Prefer hls.js (MSE)</option>
                  </select>
                  <p className="field-note">
                    Safari can use native HLS. Other browsers use hls.js where supported.
                  </p>
                </>
              ) : (
                <>
                  <label htmlFor="whep-url">WHEP endpoint URL</label>
                  <input
                    id="whep-url"
                    type="url"
                    inputMode="url"
                    placeholder="https://srs.example.com/rtc/v1/whep/?app=live&stream=demo"
                    value={whepUrl}
                    onChange={(event) => setWhepUrl(event.target.value)}
                    disabled={active}
                    required
                  />
                  <label htmlFor="ice-servers">ICE servers <span className="optional">(optional JSON)</span></label>
                  <textarea
                    id="ice-servers"
                    rows={3}
                    placeholder={'[{"urls":"stun:stun.example.com:3478"}]'}
                    value={iceServersInput}
                    onChange={(event) => setIceServersInput(event.target.value)}
                    disabled={active}
                  />
                  <p className="field-note">
                    Configure SRS candidate/UDP reachability. ICE credentials are used only in this page session.
                  </p>
                </>
              )}

              <div className="form-actions">
                <button className="button-primary" type="submit" disabled={active}>
                  <span aria-hidden="true">&gt;</span>
                  Connect stream
                </button>
                <button className="button-secondary" type="button" onClick={handleDisconnect} disabled={!active}>
                  Disconnect
                </button>
              </div>
              <p className="muted-note"><span className="audio-icon">M</span> Playback starts muted.</p>
            </form>

            {error && <div className="error-banner" role="alert">{error}</div>}
          </aside>

          <section className="playback-column" aria-label="Media playback">
            <div className="video-card">
              <div className="video-toolbar">
                <div>
                  <span className="live-indicator"><span className="status-dot" />{active ? statusLabels[status] : 'PLAYER PREVIEW'}</span>
                  <span className="video-protocol">{protocol === 'hls' ? 'HTTP LIVE STREAMING' : 'WEBRTC HTTP EGRESS PROTOCOL'}</span>
                </div>
                <span className="source-chip">{protocol === 'hls' ? 'HLS' : 'WHEP / WEBRTC'}</span>
              </div>

              <div className="player-stage">
                <LiveVideoPlayer title="MediaPipelineLayer Player">
                  <LiveVideoSkin className="mpl-player-skin">
                    {active && protocol === 'hls' && (
                      <Suspense fallback={<div className="engine-loading">Loading HLS playback engine...</div>}>
                        <HlsJsVideo
                          ref={handleVideoElement}
                          mediaRef={hlsAdapterRef}
                          className="media-video"
                          source={{
                            src: hlsUrl,
                            type: 'application/vnd.apple.mpegurl',
                            ...(playbackPreference === 'auto' ? {} : { preferPlayback: playbackPreference }),
                          }}
                          streamType="live"
                          autoPlay
                          muted
                          playsInline
                          preload="metadata"
                          onLoadStart={() => setStatus('loading')}
                          onLoadedMetadata={(event) => {
                            setStatus('ready')
                            refreshDiagnostics(event.currentTarget)
                          }}
                          onCanPlay={(event) => {
                            setStatus('ready')
                            refreshDiagnostics(event.currentTarget)
                          }}
                          onPlaying={(event) => {
                            setStatus('live')
                            refreshDiagnostics(event.currentTarget)
                          }}
                          onWaiting={() => setStatus('buffering')}
                          onTimeUpdate={(event) => refreshDiagnostics(event.currentTarget)}
                          onError={handleMediaError}
                        />
                      </Suspense>
                    )}
                    {active && protocol === 'whep' && (
                      <WhepMedia
                        endpoint={whepUrl}
                        iceServers={iceServers}
                        enabled={active}
                        onVideoElement={handleVideoElement}
                        onMediaUpdate={refreshDiagnostics}
                        onStatus={setStatus}
                        onError={setError}
                      />
                    )}
                  </LiveVideoSkin>
                </LiveVideoPlayer>
                {!active && (
                  <div className="empty-player">
                    <div className="play-emblem"><span>&gt;</span></div>
                    <p className="empty-title">Your stream appears here</p>
                    <p className="empty-copy">Configure an HLS or WHEP endpoint to begin playback.</p>
                  </div>
                )}
              </div>
              <div className="video-footer">
                <span>{active ? 'STREAM SESSION' : 'NO ACTIVE SESSION'}</span>
                <span>{protocol === 'hls' ? 'HLS.JS ADAPTER' : 'NATIVE WEBRTC'}</span>
                <span className="footer-status"><span className="status-dot" />{statusLabels[status].toUpperCase()}</span>
              </div>
            </div>

            <section className="diagnostics-panel" aria-labelledby="diagnostics-heading">
              <div className="diagnostics-header">
                <div>
                  <p className="eyebrow">RUNTIME TELEMETRY</p>
                  <h2 id="diagnostics-heading">Playback diagnostics</h2>
                </div>
                <span className="diagnostics-live">
                  <span className="status-dot" />
                  {active ? 'LIVE DATA' : 'WAITING FOR SOURCE'}
                </span>
              </div>
              <div className="metrics-grid">
                <Metric label="Playback engine" value={diagnostics.engine} />
                <Metric label="Video dimensions" value={diagnostics.dimensions} />
                <Metric label="Current time" value={formatTime(diagnostics.currentTime)} />
                <Metric label="Duration" value={formatTime(diagnostics.duration)} />
                <Metric label="Ready state" value={`${diagnostics.readyState} / 4`} />
                <Metric label="Network state" value={diagnostics.networkStateLabel} />
                <Metric label="Buffered" value={`${diagnostics.bufferedSeconds.toFixed(1)} s`} />
                <Metric label="Protocol" value={protocol.toUpperCase()} />
              </div>
              <p className="diagnostics-note">
                Browser playback state only. This panel does not measure end-to-end latency or A/V synchronization.
              </p>
            </section>
          </section>
        </div>

        <footer className="workspace-footer">
          <span>MEDIA PIPELINE LAYER <span className="footer-divider">/</span> PLAYER LAB</span>
          <span>VIDEO.JS 10 <span className="footer-divider">/</span> REACT <span className="footer-divider">/</span> HLS / WEBRTC</span>
        </footer>
      </section>
    </main>
  )
}

function Metric({ label, value }: { label: string; value: string }) {
  return (
    <div className="metric">
      <span className="metric-label">{label}</span>
      <span className="metric-value">{value}</span>
    </div>
  )
}

export default App
