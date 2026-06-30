// --- 1. feedback network, tanh nodes ---
// n channels fully cross-connected by a random matrix,
// each node saturates (tanh) and delays its mix of the others

(
x = {
	var n = 4;
	var matrix = n.collect { Array.rand(n, -1.5, 1.5) };
	var fb = LocalIn.ar(n) + Impulse.ar(0);
	var out = fb.collect {arg sig, i;
		var input = (sig * matrix[i]).sum.tanh;
		DelayC.ar(input, 0.2, 0.02.rand);
	};
	LocalOut.ar(out);
	Splay.ar(fb) * -6.dbamp

}.play
)


// --- 2. feedback network, folding nodes + filtering ---
// same idea, but nodes fold (sin) and each is band-limited by a random RLPF

(
x = {
	var n = 6;
	var matrix = n.collect { Array.rand(n, -2.0, 2.0) };
	var fb = LocalIn.ar(n) + Impulse.ar(0);
	var out = fb.collect {arg sig, i;
		var input = (sig * matrix[i]).sum.sin;
		input = RLPF.ar(input, 50.exprand(1000), 0.5);
		DelayC.ar(input, 0.2, 5.exprand(10000).reciprocal);
	};
	LocalOut.ar(out);
	Splay.ar(fb) * -6.dbamp

}.play
)


