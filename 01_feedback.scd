// server setup: block size 1 makes the feedback loop sample-accurate
Server.default.options.blockSize = 1;
Server.default.reboot;


// --- 1. the bare loop ---
// LocalIn/LocalOut close the loop, one impulse feeds it; energy stays at 1
(
{
	var fb = LocalIn.ar(1);
	var snd = Impulse.ar(0); // a single impulse at time 0
	LocalOut.ar(fb + snd);

	Limiter.ar(fb * -12.dbamp, -6.dbamp).dup;
}.scope
)


// --- 2. with delay ---
(
x = {
	var fb = LocalIn.ar(1);
	var snd = Impulse.ar(0);
	var del = DelayC.ar(fb+snd, 1, 0.01);
	LocalOut.ar(del);

	Limiter.ar(fb * -12.dbamp, -6.dbamp).dup;
}.scope
)


// --- 3. with delay and decay ---
(
x = {
	var fb = LocalIn.ar(1);
	var snd = Impulse.ar(0);
	var del = DelayC.ar(fb+snd, 1, 0.01);
	LocalOut.ar(del*0.99);

	Limiter.ar(fb * -12.dbamp, -6.dbamp).dup;
}.scope
)


x.set(\delay, 0.1)

// --- 4. with gain and noise ---
(
x = {
	var fb = LocalIn.ar(1);
	var snd = WhiteNoise.ar(0.01);
	var del = DelayC.ar(fb+snd, 1, \delay.kr(0.01, 0.1));
	LocalOut.ar(del*\gain.kr(0.9, 0.1));

	Limiter.ar(fb * -12.dbamp, -6.dbamp).dup;
}.scope
)


x.set(\delay, 0.001)
x.set(\gain, 0.999)


// --- 5. with gain and saturation ---
(
x = {
	var fb = LocalIn.ar(1).tanh;
	var snd = Impulse.ar(0);
	var del = DelayC.ar(fb+snd, 1, \delay.kr(0.01, 0.1));
	del = (del*\gain.kr(1, 0.1));
	LocalOut.ar(del);

	Limiter.ar(fb * -16.dbamp, -6.dbamp).dup;
}.scope
)

x.set(\delay, 0.1)
x.set(\gain, 20)

// add another component, filter e.g.


// --- 6. with dispersion (allpass cascade) ---
// a cascade of allpass stages disperses the feedback;
// this is where hysteresis appears (try the gain change below)
(
thisThread.randSeed = 1000;
x = {
	var fb = LocalIn.ar(1).tanh;
	var snd = fb + WhiteNoise.ar(0.01);
	//var snd = Impulse.ar(0);
	var freqs = Array.exprand(40, 1, 1000);
	// cascade of allpass stages
	freqs.do { arg freq;
		var w = tan(pi * freq / SampleRate.ir);
		var a = (w - 1) / (w + 1);
		snd = SOS.ar(snd, a, 1, 0, a.neg, 0);
	};

	snd = (snd*\gain.kr(1, 0.1));

	LocalOut.ar(snd);

	Limiter.ar(snd * -16.dbamp, -6.dbamp).dup;
}.scope
)


// this has hysteresis
x.set(\gain, 30)


// --- 7. dispersion with EQ (MIDI mapped) ---
// adds shelving / peaking EQ inside the loop; MIDI map follows below
(
thisThread.randSeed = 1000;
x = {
	var fb = LocalIn.ar(1).tanh;
	var snd = fb + WhiteNoise.ar(0.001);
	var freqs = (Array.exprand(40, 1, 20000) * \dispFac.kr(1, 0.01)).fold(1/1000, SampleRate.ir/2);

	// cascade of allpass stages
	freqs.do { arg freq;
		var w = tan(pi * freq / SampleRate.ir);
		var a = (w - 1) / (w + 1);
		snd = SOS.ar(snd, a, 1, 0, a.neg, 0);
	};
	snd = BLowShelf.ar(snd, \lowFreq.kr(50, 0.01), 1, db: \lowDb.kr(-3, 0.01));
	snd = BPeakEQ.ar(snd, \midFreq.kr(400, 0.01), \bwMid.kr(1, 0.01), db: \midDb.kr(4, 0.01));
	snd = BHiShelf.ar(snd, \highFreq.kr(5000, 0.01), 1, db: \highDb.kr(-3, 0.01)); 
	snd = (snd*\gain.kr(1, 0.1));

	LocalOut.ar(snd);

	Limiter.ar(snd * -16.dbamp, -6.dbamp).dup;
}.scope
)

x.set(\lowFreq, 190, \lowDb, 9);
x.set(\gain, 2.9)
x.set(\midFreq, 998, \midDb, 7, \bwMid, 0.2);
x.set(\highFreq, 3500, \highDb, -10);
x.set(\dispFac, 0.01)

// MIDI map (example 7)
(
MIDIClient.init;
MIDIIn.connectAll;

// table: key -> [CC number, range + warp]
~map = [
	\dispFac  -> [ 15, ControlSpec(0.25, 4,     \exp)],
	\lowFreq  -> [ 49, ControlSpec(20,   500,   \exp)],
	\lowDb    -> [ 50, ControlSpec(-24,  24,    \lin)],
	\midFreq  -> [ 29, ControlSpec(100,  6000,  \exp)],
	\bwMid    -> [ 30, ControlSpec(0.1,  4,     \exp)],
	\midDb    -> [ 31, ControlSpec(-24,  24,    \lin)],
	\highFreq -> [ 13, ControlSpec(1000, 18000, \exp)],
	\highDb   -> [ 14, ControlSpec(-24,  24,    \lin)],
	\gain     -> [ 77, ControlSpec(0,    30,     4)],
];

~map.do { |assoc|
	var name = assoc.key;
	var cc   = assoc.value[0];
	var spec = assoc.value[1];
	MIDIdef.cc(name, { |val| x.set(name, spec.map(val / 127)) }, cc);
};
)

// try out with higher sample rate
//Server.default.options.blockSize = 1;
//Server.default.options.sampleRate = 192000;
//Server.default.reboot;



// --- 8. two channels ---
// per-channel dispersion + EQ, shared cross-feedback morph
(
thisThread.randSeed = 1000;
x = {
	var cross = \cross.kr(0, 0.1);                 // 0 = internal fb, 1 = swap (1↔2)
	var fb = LocalIn.ar(2).tanh;
	var swapped = fb.reverse;
	var routed = (fb * (1 - cross)) + (swapped * cross);

	var sig = routed.collect { arg chFb, i;
		var p = { |name, dflt, lag = 0.01| (name ++ "_" ++ i).asSymbol.kr(dflt, lag) };
		var snd = chFb + WhiteNoise.ar(0.001);
		var freqs = (Array.exprand(40, 1, 20000) * p.("dispFac", 1)).fold(1/1000, SampleRate.ir/2);
		freqs.do { |freq|
			var w = tan(pi * freq / SampleRate.ir);
			var a = (w - 1) / (w + 1);
			snd = SOS.ar(snd, a, 1, 0, a.neg, 0);
		};
		snd = BLowShelf.ar(snd, p.("lowFreq", 50),  1,          db: p.("lowDb", -3));
		snd = BPeakEQ.ar(  snd, p.("midFreq", 400), p.("bwMid", 1), db: p.("midDb", 4));
		snd = BHiShelf.ar( snd, p.("highFreq", 5000), 1,        db: p.("highDb", -3));
		snd = snd * ("gain" ++ "_" ++ i).asSymbol.kr(1, 0.1);
		snd
	};
	LocalOut.ar(sig);
	Limiter.ar(sig * -16.dbamp, -6.dbamp);
}.scope
)

// channel 0
x.set(\dispFac_0, 0.2, \midFreq_0, 100, \midDb_0, 6, \lowDb_0, -9);
// channel 1
x.set(\dispFac_1, 0.4, \midFreq_1, 900, \midDb_1, 3, \highDb_1, 12);
// routing
x.set(\cross, 0.2);

// MIDI map (example 8, per-voice + cross)
(
//MIDIClient.init;
//MIDIIn.connectAll;

// per-voice template: key -> [base CC (voice 0), range + warp]
// voice 1 = base CC + 4
~map = [
	\dispFac  -> [ 15, ControlSpec(0.25, 4,     \exp)],
	\lowFreq  -> [ 49, ControlSpec(20,   500,   \exp)],
	\lowDb    -> [ 50, ControlSpec(-24,  24,    \lin)],
	\midFreq  -> [ 29, ControlSpec(100,  6000,  \exp)],
	\bwMid    -> [ 30, ControlSpec(0.1,  4,     \exp)],
	\midDb    -> [ 31, ControlSpec(-24,  24,    \lin)],
	\highFreq -> [ 13, ControlSpec(1000, 18000, \exp)],
	\highDb   -> [ 14, ControlSpec(-24,  24,    \lin)],
	\gain     -> [ 77, ControlSpec(0,    30,    4)],
];

[0, 1].do { |voice|
	~map.do { |assoc|
		var name = (assoc.key ++ "_" ++ voice).asSymbol;
		var cc   = assoc.value[0] + (voice * 4);
		var spec = assoc.value[1];
		MIDIdef.cc(name, { |val| x.set(name, spec.map(val / 127)) }, cc);
	};
};

// shared crossfade morph
MIDIdef.cc(\cross, { |val| x.set(\cross, val / 127) }, 84);

// collision guard across both voices + cross
~ccList = (~map.collect { |a| a.value[0] }) ++ (~map.collect { |a| a.value[0] + 4 }) ++ [84];
if (~ccList.asSet.size != ~ccList.size) { "duplicate CC in mapping".warn };
)


// savable presets for this two-channel mixer: see 01b_presets.scd (extra)
