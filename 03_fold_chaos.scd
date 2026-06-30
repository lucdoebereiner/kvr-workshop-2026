// --- 1. sine map ---
// x[n+1] = sin(beta * x[n])

(
~sineMap = {
	var fb = LocalIn.ar(1, 0.2);
	var map = (fb * \beta.kr(3.5, 0.1) + \phi.kr(0.1, 0.1)).sin;
	LocalOut.ar(map);
	map * 0.1 ! 2
}.play
)

~sineMap.set(\beta, 3.9);           // longer period
~sineMap.set(\beta, 3.9, \phi, 0.3); // textural change
~sineMap.set(\beta, 4.8, \phi, 0.5); // very short period
~sineMap.set(\beta, 5.8);           // another regime
~sineMap.free;

// --- 2. sweeping beta: the route to chaos ---
// listen to period doubling: silence → pitch → octave below →
// further doublings → noise

(
{
	var beta = LFTri.ar(0.05).range(0.3, 8);
	var fb = LocalIn.ar(1, 0.2);
	var map = (fb * beta).sin;
	LocalOut.ar(map);
	map * 0.1 ! 2
}.play
)


// --- 3. sensitivity to initial conditions ---
// two maps with almost identical starting values
// slowed down so we can hear the divergence

(
~sineMapICs = {
	var rate = 4; // iterations per second
	var trig = Impulse.ar(rate);
	var fb = LocalIn.ar(2, [0.2, 0.2000001]); // two ICs, close together
	var map = (fb * 3.8).sin;
	// hold each iterate until the next trigger
	var held = Latch.ar(map, trig);
	var snd = SinOsc.ar(held.linlin(-1, 1, 100, 600));
	LocalOut.ar(held);
	snd * 0.1
}.play
)
// at first the two channels sound identical
// then they diverge — this is chaos


// --- 4. sine map with delay ---
// inserting delay increases the state space dimensionality

(
~sineMapDelay = {
	var fb = LocalIn.ar(2, [0.2, 0.3]);
	var map = (fb * 3.2 + 0.05).sin;
	map = DelayC.ar(map, 0.0001, LFTri.ar([3,5].reciprocal).range(0, 0.0001));
	LocalOut.ar(map);
	map * 0.1
}.play
)





// --- 5. sine map with resonators ---
// nonlinear map coupled with linear resonant filters
// related to Tom Mudd's "gutter synthesis"

(
~filteredSineMap = {
	var n = 12;
	var fb = LocalIn.ar(1, 0.2);
	var beta = LFTri.ar(LFTri.ar(0.1).exprange(0.02, 0.5), 1.5*pi).exprange(2, 12);
	var map = (fb * beta).sin;
	map = Resonz.ar(map, Array.geom(n, 60, 1.5),
	LFTri.ar(ExpRand(0.05, 0.2!n)).exprange(0.025, 0.2));
	LocalOut.ar(map.sum);
	Splay.ar(map) * 0.4
}.play
)





// --- 6. filtered sine map, MIDI controlled ---
// 8 resonators, no modulation: beta and phi are static controls,
// each resonator has its own gain.
//   CC 13      -> beta
//   CC 14      -> phi
//   CC 77..84  -> gain of resonators 0..7

Array.geom(8, 60, 1.9).round(1)

(
~fsm = {
	var n = 8;
	var fb = LocalIn.ar(1, 0.2);
	var beta = \beta.kr(3.5, 0.1).poll;
	var phi  = \phi.kr(0.1, 0.1);
	var map = (fb * beta + phi).sin;
	// per-resonator gains gain0..gain7
	var gains = (0..n-1).collect { |i| ("gain" ++ i).asSymbol.kr(0.2, 0.1) };
	var bank = Resonz.ar(map, Array.geom(n, 60, 2.1), 0.1) * gains;
	LocalOut.ar(bank.sum); 
	Splay.ar(bank) * -3.dbamp
}.play
)

(
//MIDIClient.init;
//MIDIIn.connectAll;

// scalar controls: key -> [CC, range + warp]
~map = [
	\beta -> [ 13, ControlSpec(1.5, 12,  \exp)],
	\phi  -> [ 14, ControlSpec(0,   2pi, \lin)],
];
~map.do { |assoc|
	var name = assoc.key, cc = assoc.value[0], spec = assoc.value[1];
	MIDIdef.cc(name, { |val| ~fsm.set(name, spec.map(val / 127)) }, cc);
};

// 8 resonator gains on CC 77..84
8.do { |i|
	var name = ("gain" ++ i).asSymbol;
	var spec = ControlSpec(0, 3, 3);
	MIDIdef.cc(name, { |val| ~fsm.set(name, spec.map(val / 127)) }, 77 + i);
};
)

~fsm.free;


