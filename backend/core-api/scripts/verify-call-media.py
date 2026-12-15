"""Drive isolated browsers through the Flutter call screen with synthetic cameras/mics."""
import functools
import http.server
import json
import sys
import threading
import time
from pathlib import Path
from playwright.sync_api import sync_playwright


class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def main():
    fixture = json.load(sys.stdin)
    build = Path(__file__).resolve().parents[3] / "mobile/build/call-probe"
    assert (build / "main.dart.js").exists(), "Build the Flutter call_media_probe entry point first"
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 34893),
        functools.partial(QuietHandler, directory=str(build)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        with sync_playwright() as pw:
            args = [
                "--use-fake-device-for-media-stream", "--use-fake-ui-for-media-stream",
                "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
                "--disable-backgrounding-occluded-windows",
                "--autoplay-policy=no-user-gesture-required"]
            for kind, count in [("private", 2), ("group", 3)]:
                browsers, pages = [], []
                try:
                    for token in fixture["users"][:count]:
                        browser = pw.chromium.launch(channel="msedge", args=args)
                        browsers.append(browser)
                        ctx = browser.new_context(permissions=["camera", "microphone"])
                        def authorize(route, request, *, bearer=token):
                            route.continue_(headers={**route.request.headers, "authorization": "Bearer " + bearer})
                        ctx.route("http://127.0.0.1:34895/**", authorize)
                        ctx.add_init_script("""window.peers = [];
                          window.RTCPeerConnection = class extends RTCPeerConnection {
                            constructor(...args) {super(...args);window.peers.push(this);}
                          };""")
                        page = ctx.new_page()
                        pages.append(page)
                        page.on("requestfailed", lambda req: print("Failed resource:", req.url.split("?")[0].split("/")[2], req.failure, flush=True))
                        page.on("response", lambda resp: print("RTC credential HTTP",resp.status,flush=True) if resp.url.endswith("/video-token") else None)
                        page.on("pageerror", lambda e: print("Browser error:", str(e)[:200], flush=True))
                        page.goto("http://127.0.0.1:34893/?room="+fixture[kind]+"&type="+kind,
                                  wait_until="domcontentloaded", timeout=60000)
                    for page in pages:
                        deadline = time.monotonic() + 100
                        while time.monotonic() < deadline:
                            counts = page.evaluate("""async () => {
                          const audio = new Set(), video = new Set();
                          for(const [i,pc] of window.peers.entries()) {
                            for(const s of (await pc.getStats()).values()) {
                              if(s.type !== 'inbound-rtp' || !(s.bytesReceived > 0)) continue;
                              if(s.kind === 'audio') audio.add(i+':'+s.ssrc);
                              if(s.kind === 'video' && s.framesDecoded > 0) video.add(i+':'+s.ssrc);
                            }
                          }
                          return [audio.size, video.size];
                        }""")
                            if min(counts) >= count - 1:
                                print("Received remote audio/video streams:", counts, flush=True)
                                break
                            page.wait_for_timeout(500)
                        else:
                            for participant in pages:
                                print("Browser media:", participant.evaluate("""async () =>
                                  Promise.all(window.peers.map(async pc => ({
                                    state:pc.connectionState, tracks:[...(await pc.getStats()).values()]
                                     .filter(s=>['outbound-rtp','inbound-rtp'].includes(s.type))
                                     .map(s=>[s.type,s.kind,s.bytesSent||s.bytesReceived||0,s.framesDecoded||0])
                                  })))"""),flush=True)
                            raise AssertionError(f"{kind} media timeout, streams received: {counts}")
                    print(kind, "call verified: all", count, "clients received audio and decoded remote video", flush=True)
                finally:
                    for browser in browsers:
                        browser.close()
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
