// ============================================================
// Savable presets / parameter snapshots for the two-channel mixer.
// First run example 8 (two channels) in 01_feedback.scd so that the
// synth `x` is playing, then evaluate this whole block once.
// ============================================================

(
// ---- live state + preset store ----
~state   = IdentityDictionary.new;   // param name -> current mapped value
~presets = IdentityDictionary.new;   // preset name -> snapshot dictionary

// seed ~state from the synth's defaults so a snapshot is complete
// even for controls you haven't touched yet
~defaults = (
    dispFac: 1, lowFreq: 50, lowDb: -3, midFreq: 400, bwMid: 1,
    midDb: 4, highFreq: 5000, highDb: -3, gain: 1
);
2.do { arg voice;
    ~defaults.keysValuesDo { |k, v|
        ~state[(k ++ "_" ++ voice).asSymbol] = v;
    };
};
~state[\cross] = 0;

// ---- set a param: update both the synth and the live state ----
// use this instead of x.set so snapshots always reflect reality
~setp = { arg param, val;
    ~state[param] = val;
    x.set(param, val);
};

// ---- snapshot / recall ----
~save = { arg name;
    ~presets[name] = ~state.copy;          // freeze current values
    ("saved preset: " ++ name).postln;
};

~recall = { arg name;
    var snap = ~presets[name];
    if (snap.isNil) {
        ("no preset: " ++ name).warn;
    } {
        snap.keysValuesDo { |param, val|
            ~state[param] = val;           // keep live state in sync
            x.set(param, val);             // synth's own .kr lag smooths it
        };
        ("recalled: " ++ name).postln;
    };
};

~listPresets = { ~presets.keys.postln };

// ---- save / load the whole preset store to/from disk ----
// stored as a human-readable .scd file you can inspect and hand-edit;
// asCompileString -> file, interpret <- file (round-trips exactly)
~presetFile = "~/feedback_presets.scd".standardizePath;   // edit path to taste

~writePresets = {
    var f = File(~presetFile, "w");
    f.write(~presets.asCompileString);
    f.close;
    ("wrote " ++ ~presets.size ++ " presets -> " ++ ~presetFile).postln;
};

~readPresets = {
    if (File.exists(~presetFile)) {
        ~presets = File.readAllString(~presetFile).interpret;
        ("loaded " ++ ~presets.size ++ " presets <- " ++ ~presetFile).postln;
    } {
        ("no preset file at " ++ ~presetFile).warn;
    };
};

// ---- MIDI map that writes through ~state ----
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

MIDIClient.initialized.not.if { MIDIClient.init; MIDIIn.connectAll };

2.do { arg voice;
    ~map.do { arg assoc;
        var name = (assoc.key ++ "_" ++ voice).asSymbol;
        var cc   = assoc.value[0] + (voice * 4);
        var spec = assoc.value[1];
        MIDIdef.cc(name, { |val| ~setp.(name, spec.map(val / 127)) }, cc);
    };
};

// shared crossfade morph
MIDIdef.cc(\cross, { |val| ~setp.(\cross, val / 127) }, 84);
)

// ---- usage ----
~save.(\a);                 // store current snapshot under \a

~save.(\b);                 // a second, different snapshot

~recall.(\a);               // jump back to \a (kr lags smooth the move)
~recall.(\b);

~listPresets.();            // see what's stored

// persist to disk and reload (e.g. in a later session)
~writePresets.();           // -> ~/feedback_presets.scd
~readPresets.();            // <- repopulates ~presets
~recall.(\a);               // recall a preset loaded from disk
