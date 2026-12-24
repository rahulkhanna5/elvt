// Finds body joints in the camera picture, on this device. No picture is sent anywhere.
// The library and model (about 15 MB, Apache-2.0) load the first time the camera is used.
const LIB = 'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.21';
const MODEL = 'https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task';
const JOINTS = { 0: 'nose', 11: 'shoulderL', 12: 'shoulderR', 13: 'elbowL', 14: 'elbowR', 15: 'wristL', 16: 'wristR', 23: 'hipL', 24: 'hipR', 25: 'kneeL', 26: 'kneeR', 27: 'ankleL', 28: 'ankleR' };
let finder, stream, run = 0;

async function load() {
  if (finder) return finder;
  const { FilesetResolver, PoseLandmarker } = await import(`${LIB}/vision_bundle.mjs`);
  const files = await FilesetResolver.forVisionTasks(`${LIB}/wasm`);
  const make = (delegate) => PoseLandmarker.createFromOptions(files, { baseOptions: { modelAssetPath: MODEL, delegate }, runningMode: 'VIDEO', numPoses: 1 });
  finder = await make('GPU').catch(() => make('CPU'));
  return finder;
}

window.deltoidPose = {
  async start(video, onFrame) {
    this.stop();
    const mine = ++run;
    if (!navigator.mediaDevices?.getUserMedia) return 'This browser cannot use the camera here.';
    try {
      stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'user', width: { ideal: 640 }, height: { ideal: 480 } }, audio: false });
    } catch (e) {
      return e.name === 'NotAllowedError' ? 'Allow the camera in your browser, then try again.' : 'No camera was found.';
    }
    if (mine !== run) { stream.getTracks().forEach((t) => t.stop()); return null; }
    video.srcObject = stream;
    let find;
    try {
      [find] = await Promise.all([load(), video.play()]);
    } catch (e) {
      console.error('Pose model failed', e);
      if (mine === run) this.stop();
      return 'The counter could not load. Check your connection and try again.';
    }
    let last = -1;
    const step = () => {
      if (mine !== run) return;
      if (video.videoWidth && video.currentTime !== last) {
        last = video.currentTime;
        const now = performance.now(), hit = find.detectForVideo(video, now).landmarks?.[0], w = video.videoWidth, h = video.videoHeight, p = {};
        if (hit) for (const [i, name] of Object.entries(JOINTS)) p[name] = [hit[i].x * w, hit[i].y * h, hit[i].visibility ?? 1];
        onFrame(JSON.stringify({ w, h, t: Math.round(now), p }));
      }
      requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
    return null;
  },
  stop() {
    run++;
    stream?.getTracks().forEach((t) => t.stop());
    stream = undefined;
  },
};
