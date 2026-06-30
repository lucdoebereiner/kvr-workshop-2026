
// --- 1. Comparator ---
// Pure reaction, no memory: output is +1 if input > 0, else -1.
// Near the threshold, noise causes constant jittering between states.

(
~comparator = {
	var input      = SinOsc.ar(70) + WhiteNoise.ar(0.3);
	var trigger    = input > 0;              // 0 or 1
	var normalized = (trigger * 2) - 1;     // map to -1 or +1
	normalized * -6.dbamp
}.play;
)


// --- 2. Schmitt oscillator ---
// The key step: feed the output back into itself through an inverting ramp.
// The ramp always drives toward the opposite of the current state.
// When it crosses the threshold, the state flips, and the ramp reverses.
// Oscillation emerges from a system with no oscillator inside it.

(
~schmittOsc = {arg lo = -0.5, hi = 0.5, k = 0.05;
	var fb       = LocalIn.ar(2, [0.0, -1.0]); // [ramp, comparator state]
	var ramp     = fb[0];
	var state    = fb[1];
	// Schmitt trigger: hold state unless a threshold is crossed
	var index    = ((ramp < lo) + (2 * (ramp > hi))).clip(0, 2);
	var newState = Select.ar(index, [state, K2A.ar(-1.0), K2A.ar(1.0)]);
	// inversion: the ramp always drives toward the opposite of the current state
	var newRamp  = ramp + (k * (newState.neg - ramp));
	LocalOut.ar([newRamp, newState]);
	newRamp * -6.dbamp
}.play;
)

// lower k: slower ramp, lower frequency
~schmittOsc.set(\k, 0.01);
// asymmetric thresholds: unequal duty cycle, different timbre
~schmittOsc.set(\lo, -0.4);
// strongly asymmetric: unequal rise and fall times
~schmittOsc.set(\lo, -0.9, \hi, 0.8);
~schmittOsc.free;


// --- 3. Modulated Schmitt oscillator ---
// The thresholds themselves move slowly, creating evolving timbres.

(
~schmittOscMod = {arg k = 0.01, modLo = 0.077, modHi = 0.067;
	var fb       = LocalIn.ar(2, [0.0, -1.0]);
	var ramp     = fb[0];
	var state    = fb[1];
	var lo = SinOsc.ar(modLo.lag(0.1)).range(-1.0,-0.1);
	var hi = SinOsc.ar(modHi.lag(0.1)).range(0.1,1.0);
	var index    = ((ramp < lo) + (2 * (ramp > hi))).clip(0, 2);
	var newState = Select.ar(index, [state, K2A.ar(-1.0), K2A.ar(1.0)]);
	var newRamp  = ramp + (k * (newState.neg - ramp));
	LocalOut.ar([newRamp, newState]);
	newRamp * -6.dbamp
}.play;
)

~schmittOscMod.set(\modLo, 105.9, \modHi, 42.8);


// --- 4. Coupled oscillators (2 channels) ---
// Two Schmitt oscillators with mutual feedback.
// Each ramp is perturbed by the other, scaled by coupling strength c.
// Weak coupling: independent rates, subtle beating.
// Strong coupling: phase locking, one common pitch.
// Very strong: noisy collective behavior, or the system finds a fixed point.

(
~coupledOsc = {arg lo = -0.5, hi = 0.5, k1 = 0.05, k2 = 0.03, c = 0.003;
	var fb      = LocalIn.ar(4, [0.0, -1.0, 0.0, 1.0]);
	var ramp1   = fb[0];
	var state1  = fb[1];
	var ramp2   = fb[2];
	var state2  = fb[3];
	var index1    = ((ramp1 < lo) + (2 * (ramp1 > hi))).clip(0, 2);
	var newState1 = Select.ar(index1, [state1, K2A.ar(-1.0), K2A.ar(1.0)]);
	var index2    = ((ramp2 < lo) + (2 * (ramp2 > hi))).clip(0, 2);
	var newState2 = Select.ar(index2, [state2, K2A.ar(-1.0), K2A.ar(1.0)]);
	// each ramp drives toward its own inverted state,
	// perturbed by the other oscillator's ramp
	var newRamp1  = ramp1 + (k1 * (newState1.neg - ramp1)) + (c * k1 * ramp2);
	var newRamp2  = ramp2 + (k2 * (newState2.neg - ramp2)) + (c * k2 * ramp1);
	LocalOut.ar([newRamp1, newState1, newRamp2, newState2]);
	[newRamp1, newRamp2] * -6.dbamp
}.play;
)

// weak coupling: independent rates, subtle beating
~coupledOsc.set(\c, 0.1,  \k1, 0.004,  \k2, 0.023,  \lo, -0.9, \hi, 0.67);
// moderate coupling: frequency pulling, phase locking begins
~coupledOsc.set(\c, 0.43, \k1, 0.0083, \k2, 0.0133, \lo, -0.5,  \hi, 0.5);
// strong coupling: one common pitch, internal variation
~coupledOsc.set(\c, 0.9,  \k1, 0.05,   \k2, 0.032,  \lo, -0.8,  \hi, 0.67);
// very strong coupling: noisy collective behavior
~coupledOsc.set(\c, 1.9,  \k1, 0.05,   \k2, 0.049,  \lo, -0.4,  \hi, 0.7);
// large k ratio: complex rhythmic patterns emerge
~coupledOsc.set(\c, 1.25, \k1, 0.043,  \k2, 0.234,  \lo, -0.04, \hi, 0.5);
// fixed point: oscillation stops, system finds stable equilibrium
~coupledOsc.set(\c, 1.0,  \k1, 0.05,   \k2, 0.015,  \lo, -0.7,  \hi, 0.7);
~coupledOsc.free;


// --- 5. Tri-coupled oscillators (3 channels) ---
// Three oscillators in a directed cycle: 1←2, 2←3, 3←1.
// Independent coupling strengths per direction.

(
~triCoupledOsc = {arg lo = -0.5, hi = 0.5,
    k1 = 0.05, k2 = 0.03, k3 = 0.04,
    c1 = 0.3, c2 = 0.3, c3 = 0.3;
    var fb      = LocalIn.ar(6, [0.0, -1.0, 0.0, 1.0, 0.0, -1.0]);
    var ramp1   = fb[0];
    var state1  = fb[1];
    var ramp2   = fb[2];
    var state2  = fb[3];
    var ramp3   = fb[4];
    var state3  = fb[5];
    var index1    = ((ramp1 < lo) + (2 * (ramp1 > hi))).clip(0, 2);
    var newState1 = Select.ar(index1, [state1, K2A.ar(-1.0), K2A.ar(1.0)]);
    var index2    = ((ramp2 < lo) + (2 * (ramp2 > hi))).clip(0, 2);
    var newState2 = Select.ar(index2, [state2, K2A.ar(-1.0), K2A.ar(1.0)]);
    var index3    = ((ramp3 < lo) + (2 * (ramp3 > hi))).clip(0, 2);
    var newState3 = Select.ar(index3, [state3, K2A.ar(-1.0), K2A.ar(1.0)]);
    var newRamp1  = ramp1 + (k1 * (newState1.neg - ramp1)) + (c1 * k1 * ramp2);
    var newRamp2  = ramp2 + (k2 * (newState2.neg - ramp2)) + (c2 * k2 * ramp3);
    var newRamp3  = ramp3 + (k3 * (newState3.neg - ramp3)) + (c3 * k3 * ramp1);
    LocalOut.ar([newRamp1, newState1, newRamp2, newState2, newRamp3, newState3]);
    Splay.ar([newRamp1, newRamp2, newRamp3]) * -6.dbamp
}.play;
)

~triCoupledOsc.set(\c1, 0.1, \c2, 0.1, \c3, 0.1, \k1, 0.004, \k2, 0.013, \k3, 0.023, \lo, -0.9, \hi, 0.67);
~triCoupledOsc.set(\c1, 0.1, \c2, 0.02, \c3, 0.2, \k1, 0.004, \k2, 0.013, \k3, 0.023, \lo, -0.9, \hi, 0.67);
~triCoupledOsc.set(\c1, 0.1, \c2, 0.02, \c3, 0.1, \k1, 0.01, \k2, 0.023, \k3, 0.033, \lo, -0.9, \hi, 0.67);
~triCoupledOsc.set(\c1, 0.01, \c2, 0.025, \c3, 0.02, \k1, 0.012, \k2, 0.023, \k3, 0.033, \lo, -0.9, \hi, 0.67);
~triCoupledOsc.set(\c1, 1.5, \c2, 0.1, \c3, 1.5, \k1, 0.018, \k2, 0.022, \k3, 0.014, \lo, -0.5, \hi, 0.5);

~triCoupledOsc.free;


// --- 6. Towards chaos: delayed, folded coupling ---
// The tri-coupled ring of #5, but each coupling path is delayed and folded
// through a sine. beta sets the fold depth, the route from locking to chaos.

(
~chaosCoupledOsc = {arg lo = -0.5, hi = 0.5,
    k1 = 0.05, k2 = 0.03, k3 = 0.04,
    c1 = 0.3, c2 = 0.3, c3 = 0.3,
    beta = 1.0, delay = 0.002;
    var fb      = LocalIn.ar(6, [0.0, -1.0, 0.0, 1.0, 0.0, -1.0]);
    var ramp1   = fb[0];
    var state1  = fb[1];
    var ramp2   = fb[2];
    var state2  = fb[3];
    var ramp3   = fb[4];
    var state3  = fb[5];
    // coupling: delay the neighbour's ramp, then fold it through a sine
    var couple  = { |x| (beta * DelayC.ar(x, 0.05, delay.lag(0.1))).sin };
    var index1    = ((ramp1 < lo) + (2 * (ramp1 > hi))).clip(0, 2);
    var newState1 = Select.ar(index1, [state1, K2A.ar(-1.0), K2A.ar(1.0)]);
    var index2    = ((ramp2 < lo) + (2 * (ramp2 > hi))).clip(0, 2);
    var newState2 = Select.ar(index2, [state2, K2A.ar(-1.0), K2A.ar(1.0)]);
    var index3    = ((ramp3 < lo) + (2 * (ramp3 > hi))).clip(0, 2);
    var newState3 = Select.ar(index3, [state3, K2A.ar(-1.0), K2A.ar(1.0)]);
    var newRamp1  = ramp1 + (k1 * (newState1.neg - ramp1)) + (c1 * k1 * couple.(ramp2));
    var newRamp2  = ramp2 + (k2 * (newState2.neg - ramp2)) + (c2 * k2 * couple.(ramp3));
    var newRamp3  = ramp3 + (k3 * (newState3.neg - ramp3)) + (c3 * k3 * couple.(ramp1));
    LocalOut.ar([newRamp1, newState1, newRamp2, newState2, newRamp3, newState3]);
    Splay.ar([newRamp1, newRamp2, newRamp3]) * -6.dbamp
}.play;
)

// start near the locked regime of #5, then push toward chaos:
~chaosCoupledOsc.set(\beta, 1.0, \c1, 0.3, \c2, 0.3, \c3, 0.3);            // gentle, ~ like #5
~chaosCoupledOsc.set(\beta, 4, \c1, 1.0, \c2, 1.0, \c3, 1.0);             // folds — irregular
~chaosCoupledOsc.set(\beta, 8, \delay, 0.01);                            // delayed fold — wandering
~chaosCoupledOsc.set(\beta, 12, \c1, 2, \c2, 1.5, \c3, 2, \delay, 0.02); // broadband chaos
~chaosCoupledOsc.set(\beta, 6, \k1, 0.12, \k2, 0.04, \k3, 0.09);          // faster ramps, jittery
~chaosCoupledOsc.free;


