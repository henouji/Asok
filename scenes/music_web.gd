class_name MusicWeb
extends RefCounted
## Plays the music in the web version, through the browser instead of the engine. The engine (4.7) decodes a whole
## track at once there, which stops the game for a moment; it leaves a gap where a loop starts again, goes back to the
## wrong place after a pause, and plays on in a hidden tab. The browser decodes on the side and loops without a gap.

const CODE := """
window.asokMusic = (() => {
	const ctx = new AudioContext({ sampleRate: 44100 });
	const gain = ctx.createGain();
	gain.gain.value = 0;
	gain.connect(ctx.destination);
	let src = null, from = 0, turn = 0;
	// a page may only make sound after the first click or key, and should not while it is hidden
	const wake = () => { if (!document.hidden && ctx.state !== 'running') ctx.resume(); };
	for (const e of ['pointerdown', 'pointerup', 'touchend', 'click', 'keydown']) window.addEventListener(e, wake, true);
	document.addEventListener('visibilitychange', () => document.hidden ? ctx.suspend() : wake());
	const stop = () => { turn++; if (src) { src.stop(); src.disconnect(); src = null; } };
	return {
		play(base64, at) {
			stop();
			const mine = turn;
			fetch('data:audio/ogg;base64,' + base64).then(r => r.arrayBuffer()).then(b => ctx.decodeAudioData(b)).then(buffer => {
				if (mine !== turn) return;   // something else was asked for meanwhile
				src = ctx.createBufferSource();
				src.buffer = buffer;
				src.loop = true;
				src.connect(gain);
				src.start(0, at);
				from = ctx.currentTime - at;
			}).catch(e => console.warn('music: ' + e));   // a browser without Ogg: no music
		},
		stop,
		started: () => src !== null,
		position: () => src ? (ctx.currentTime - from) % src.buffer.duration : 0,
		volume(v) { gain.gain.setTargetAtTime(v, ctx.currentTime, 0.015); },
	};
})();
"""

var _js: JavaScriptObject

func _init() -> void:
	JavaScriptBridge.eval(CODE, true)
	_js = JavaScriptBridge.get_interface("asokMusic")

func play(file: String, at: float) -> void:
	_js.play(Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(file)), at)

func stop() -> void:
	_js.stop()

## False while the browser still decodes the track.
func started() -> bool:
	return _js.started()

func position() -> float:
	return _js.position()

## 0 to 1, as amplitude.
func volume(v: float) -> void:
	_js.volume(v)
