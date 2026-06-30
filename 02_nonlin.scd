// --- 1. tanh as a saturator ---
// f(x) = tanh(beta * x) / tanh(beta)
// a smooth soft clipper — try different beta values

(
~tanh = {
	var beta = \beta.kr(1, 0.1);
	var x = SinOsc.ar(200);
	var shaped = (beta * x).tanh / beta.tanh;
	shaped.dup * 0.2
}.play
)

~tanh.set(\beta, 1);    // nearly clean
~tanh.set(\beta, 3);    // mild saturation — odd harmonics start
~tanh.set(\beta, 10);   // heavy clipping
~tanh.set(\beta, 20);   // near-square wave
~tanh.free;


// --- 2. sine wavefolder ---
// f(x) = sin(beta * x)
// the output folds back — not clipping but folding

(
~fold = {
	var beta = \beta.kr(1, 0.1);
	var x = SinOsc.ar(200);
	var shaped = (beta * x).sin;
	shaped.dup * 0.2
}.play
)

~fold.set(\beta, 1);    // one fold — nearly linear
~fold.set(\beta, 3);    // several folds — harmonics grow fast
~fold.set(\beta, 6);    // dense folding — rich spectrum
~fold.set(\beta, 12);   // extreme — listen how different from clipping
~fold.free;


// --- 3. wavefolder with asymmetry (phi) ---
// f(x) = sin(beta * x + phi)
// phi breaks the odd-harmonic symmetry — even harmonics appear

(
~foldPhi = {
	var beta = \beta.kr(3, 0.1);
	var phi = \phi.kr(0, 0.1);
	var x = SinOsc.ar(200);
	var shaped = (beta * x + phi).sin;
	LeakDC.ar(shaped).dup * 0.2
}.play
)

~foldPhi.set(\beta, 3, \phi, 0);     // symmetric — odd harmonics only
~foldPhi.set(\beta, 3, \phi, 0.5);   // asymmetry — even harmonics appear
~foldPhi.set(\beta, 3, \phi, pi/2);  // maximum asymmetry
~foldPhi.set(\beta, 6, \phi, 0.3);   // denser folds + asymmetry
~foldPhi.free;


// --- 4. combination tones: two sines through a nonlinearity ---
// a linear system cannot create new frequencies
// a nonlinearity can: sum and difference tones appear

// two sines through tanh — listen for combination tones
(
~combTanh = {
	var beta = \beta.kr(1, 0.1);
	var x = SinOsc.ar(200) + SinOsc.ar(250);
	var shaped = (beta * x * 0.5).tanh / beta.tanh;
	shaped.dup * 0.2
}.play
)

~combTanh.set(\beta, 3);   // mild — first combination tones
~combTanh.set(\beta, 10);  // dense intermodulation
~combTanh.free;

// same two sines through the wavefolder — different combinations
(
~combFold = {
	var beta = \beta.kr(1, 0.1);
	var x = SinOsc.ar(200) + SinOsc.ar(250);
	var shaped = (beta * x * 0.5).sin;
	shaped.dup * 0.2
}.play
)

~combFold.set(\beta, 3);
~combFold.set(\beta, 6);
~combFold.free;


// --- 5. waveshaper GUI ---
// two waveshapers (tanh saturator and sine wavefolder)
// with two input sines and beta modulation

(
s.waitForBoot {
    SynthDef(\wshape, {
        var f1 = \freq1.kr(200, 0.1), f2 = \freq2.kr(0, 0.1);
        var a1 = \amp1.kr(1, 0.1), a2 = \amp2.kr(1, 0.1);
        var beta = \beta.kr(1, 0.1), phi = \phi.kr(0, 0.1);
        var bmod = \bmod.kr(0, 0.1), brate = \brate.kr(1, 0.1);
        var amp = \amp.kr(0.3, 0.1);
        var x, bm, b, sig;
        x = SinOsc.ar(f1) * a1;
        x = x + (SinOsc.ar(f2) * a2 * (f2 > 0));
        x = x / (1 + (f2 > 0));
        bm = SinOsc.kr(brate) * bmod;
        b = (beta + bm).max(0.1);
        sig = Select.ar(\type.kr(0), [
            (b.tanh.reciprocal * (b * x).tanh),
            (b * x + phi).sin
        ]);
        Out.ar(0, (sig * amp).dup);
    }).add;
    s.sync;

    {
        var syn = Synth(\wshape);
        var w = Window("Waveshaper", Rect(200, 200, 400, 380)).front;
        var types = ["tanh(bx)/tanh(b)", "sin(bx+phi)"];
        var y = 10, curType = 0;
        var phiViews, betaLbl, betaValTxt, betaSld;
        var sl = { |label, spec, param|
            var lbl = StaticText(w, Rect(10, y, 100, 20)).string_(label);
            var txt = StaticText(w, Rect(320, y, 70, 20));
            var sld = Slider(w, Rect(115, y, 200, 20)).action_({ |v|
                var val = spec.map(v.value);
                syn.set(param, val);
                txt.string_(val.round(0.01).asString);
            }).valueAction_(spec.unmap(spec.default));
            y = y + 28;
            [lbl, sld, txt]
        };
        var doBeta = { |val|
            var b = val.linlin(0, 1, 0.1, 20);
            syn.set(\beta, b);
            betaValTxt.string_(b.round(0.01).asString);
        };
        PopUpMenu(w, Rect(10, y, 370, 24))
            .items_(types)
            .action_({ |m|
                curType = m.value;
                syn.set(\type, m.value);
                phiViews.do { |v| v.visible_(curType == 1) };
            });
        y = y + 32;
        sl.("freq 1", ControlSpec(50, 2000, \exp, 0, 200), \freq1);
        sl.("amp 1", ControlSpec(0, 1, \lin, 0, 1), \amp1);
        sl.("freq 2", ControlSpec(0, 2000, \lin, 0, 0), \freq2);
        sl.("amp 2", ControlSpec(0, 1, \lin, 0, 1), \amp2);
        betaLbl = StaticText(w, Rect(10, y, 100, 20)).string_("beta");
        betaValTxt = StaticText(w, Rect(320, y, 70, 26));
        betaSld = Slider(w, Rect(115, y, 200, 20));
        betaSld.action_({ |v| doBeta.(v.value) });
        betaSld.valueAction_(0.5);
        y = y + 28;
        phiViews = sl.("phi", ControlSpec(0, 2pi, \lin, 0, 0), \phi);
        phiViews.do { |v| v.visible_(false) };
        sl.("b mod amt", ControlSpec(0, 10, \lin, 0, 0), \bmod);
        sl.("b mod rate", ControlSpec(0.1, 20, \exp, 0, 1), \brate);
        sl.("amp", ControlSpec(0, 1, \lin, 0, 0.3), \amp);
        w.onClose_({ syn.free });
    }.defer;
};
)



