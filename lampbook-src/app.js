(function () {

  // عدّاد الاستثناءات المكتومة: الاستثناء اللي بيتاكل في صمت بيدّي إحساس كاذب إن الكود شغال.
  // كل catch بيسجّل هنا، والرقم بيظهر على الشاشة في وضع التشخيص.
  window.__lbT0 = performance.now();
  window.__lbSwallowed = 0;
  window.__lbErrList = [];
  function __lbErr(where, e) {
    try {
      window.__lbSwallowed++;
      var msg = (e && (e.message || e)) + '';
      if (window.__lbErrList.length < 30) window.__lbErrList.push(where + ': ' + msg);
      if (window.__lbSwallowed <= 40) console.log('LBCON SWALLOW ' + where + ' ' + msg);
    } catch (x) { __lbErr('c1', x);}
  }
  function arNum(n, dec, nogrp) {
    var d = (dec == null) ? 0 : dec;
    var str = Number(n).toFixed(d);
    var parts = str.split('.');
    if (!nogrp) parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, '\u066C');
    return parts.join('\u066B').replace(/[0-9]/g, function (c) { return '٠١٢٣٤٥٦٧٨٩'[+c]; });
  }
  function fromAr(str) {
    return String(str).replace(/[٠-٩]/g, function (c) { return '٠١٢٣٤٥٦٧٨٩'.indexOf(c); })
      .replace(/\u066B/g, '.').replace(/\u066C/g, '').replace(/[^0-9.]/g, '');
  }
  function ar(x) {
    // الفاصلة بتتحول بس لما تكون بين رقمين، عشان نقطة آخر الجملة تفضل نقطة
    // (قبل كده ar() كانت بتحول كل نقطة لـ٫ فكانت الجمل بتنتهي بفاصلة عشرية)
    return String(x)
      .replace(/([0-9])[.,]([0-9])/g, function (m, a, b, off, s) {
        return a + (s.charAt(off + 1) === ',' ? '\u066C' : '\u066B') + b;
      })
      .replace(/[0-9]/g, function (c) { return '٠١٢٣٤٥٦٧٨٩'[+c]; });
  }
  var D = window.LB, BODIES = D.bodies, byId = {}, KM = 6371, AU_KM = 149597870.7;
  var sbEl = null;
  var audioCtx = null, musicGain = null, sfxGain = null, musicOn = false, musicMood = 0, musicLP = null;
  var padVoices = [], padChord = 0, padTimer = null;
  var CHORDS = [
    [220.00, 261.63, 329.63, 440.00],
    [174.61, 220.00, 261.63, 349.23],
    [261.63, 329.63, 392.00, 523.25],
    [196.00, 246.94, 293.66, 392.00]
  ];
  function makeReverb(ctx) {
    var len = Math.floor(ctx.sampleRate * 2.4);
    var buf = ctx.createBuffer(2, len, ctx.sampleRate);
    for (var ch = 0; ch < 2; ch++) {
      var d = buf.getChannelData(ch);
      for (var i2 = 0; i2 < len; i2++) {
        d[i2] = (Math.random() * 2 - 1) * Math.pow(1 - i2 / len, 2.6);
      }
    }
    var conv = ctx.createConvolver();
    conv.buffer = buf;
    return conv;
  }
  function initAudio() {
    if (audioCtx) return;
    var AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    audioCtx = new AC();
    var master = audioCtx.createGain();
    master.gain.value = 0.30;
    master.connect(audioCtx.destination);
    musicGain = audioCtx.createGain(); musicGain.gain.value = 0; musicGain.connect(master);
    sfxGain = audioCtx.createGain(); sfxGain.gain.value = 0.18; sfxGain.connect(master);
    var lp = audioCtx.createBiquadFilter();
    lp.type = 'lowpass'; lp.frequency.value = 950; lp.Q.value = 0.6;
    musicLP = lp;
    var rev = makeReverb(audioCtx);
    var wet = audioCtx.createGain(); wet.gain.value = 0.35;
    lp.connect(musicGain);
    lp.connect(rev); rev.connect(wet); wet.connect(musicGain);
    padVoices = [];
    CHORDS[0].forEach(function (f) {
      [-4, 4].forEach(function (cents) {
        var o = audioCtx.createOscillator();
        o.type = 'sine';
        o.frequency.value = f;
        o.detune.value = cents;
        var g = audioCtx.createGain();
        g.gain.value = 0.055;
        o.connect(g); g.connect(lp);
        o.start();
        padVoices.push({ o: o, base: f, det: cents });
      });
    });
    padChord = 0;
  }
  function padStep() {
    if (!audioCtx) return;
    padChord = (padChord + 1) % CHORDS.length;
    var now = audioCtx.currentTime;
    var chord = CHORDS[padChord];
    padVoices.forEach(function (v, idx) {
      var target = chord[idx % chord.length];
      v.o.frequency.cancelScheduledValues(now);
      v.o.frequency.setValueAtTime(v.o.frequency.value, now);
      v.o.frequency.exponentialRampToValueAtTime(target, now + 2.2);
    });
  }
  function sfx(freq, dur) {
    if (!audioCtx || !musicOn) return;
    var o = audioCtx.createOscillator(), g = audioCtx.createGain();
    o.type = 'triangle'; o.frequency.value = freq;
    var t = audioCtx.currentTime;
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.22, t + 0.012);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g); g.connect(sfxGain); o.start(); o.stop(t + dur + 0.03);
  }
  BODIES.forEach(function (b, i) { byId[b.id] = b; b._m0 = i * 2.399; });

  var HIRES = { earth: 'tex4k/earth.jpg', mars: 'tex4k/mars.jpg', moon: 'tex4k/moon.jpg' };
  // خرائط نتوءات مولّدة من نفس تكسترات الأجسام (Sobel على السطوع). قراءة تكسترة واحدة
  // وقت الرسم، فتكلفتها زي تكسترة عادية — بتدّي إحساس تضاريس عند التقريب بدل سطح أملس.
  var NORMS = { earth: 'texn/earth_n.jpg', moon: 'texn/moon_n.jpg', mars: 'texn/mars_n.jpg' };
  var normTex = {}, normLoading = {};
  // relief strength per body as a fraction of drawn radius; the map itself is the height field (no invented texture)
  var BUMP = { mercury: 0.030, venus: 0.014, earth: 0.020, mars: 0.028, moon: 0.032,
               pluto: 0.030, ceres: 0.030 };  // rocky bodies only: bump on a gas-giant band map aliases into stripes
  var hiTex = {}, hiLoading = {};

  var stage = document.getElementById('stage'), cv = document.getElementById('gl');
  var chips = document.getElementById('chips'), bname = document.getElementById('bname'),
  sbEl = null;  // شريط المقياس اتشال من البناء
      bmeta = document.getElementById('bmeta'), factsEl = document.getElementById('facts'),
      video = document.getElementById('video'), credits = document.getElementById('credits'),
      speedEl = document.getElementById('spd'), clockEl = document.getElementById('clock'),
      hint = document.getElementById('hint'), photo = document.getElementById('photo'),
      nogl = document.getElementById('nogl'), modeLabel = document.getElementById('modelabel'),
      farHintEl = document.getElementById('farhint'),
      spaceEl = document.getElementById('spaceview'), travelList = document.getElementById('travellist');

  var mode = 'simple';
  var renderer, scene, camera, sunLight, glow = null, starSphere = null, belt = null, saturnRing = null, ringMats = [], sunDisc = null, sunMat = null;
  var meshes = [], pivots = {}, orbitLines = [], orbitOuter = null;
  var texBroken = false, texFail = [], texTest = null, lodFrame = 0, glBroken = false;
  var starPoints = null, starPos = [], sunMarker = null, cosmoSun = null, focusStar = null;
  var galSprites = [], galGlows = [], focusGal = null, glowTex = null, starLabels = [];
  var deepSprites = [], deepClouds = [], nebSprites = [], deepLabels = [], focusDeep = null, cmbMesh = null;
  var nebTexCache = {}, bhTex = null;
  var focusId = 'sun', simDays = 0, speed = 0.5, playing = true;
  var pitchBias = 0.0;
  var theta = 0.6, phi = 0.24, camR = 11, camRTarget = 11, userZoomed = false;
  var target = null, fly = null;

  function dispRadius(km) {
    if (mode === 'real') return 1.9 * (km / AU_KM);
    var r = 0.062 * Math.pow(km / KM, 0.32);
    return Math.min(km > 100000 ? 0.05 : 0.075, r);
  }
  /* عرض مكبّر: في المشهد الرئيسي أنصاف الأقطار مكبّرة ٣× عشان الكواكب تبان أقراص مش نقط.
     الوضع الحقيقي (mode === 'real') وتاب «الأحجام» هما اللي بالمقياس الحقيقي ١٠٠٪. */
  var BODY_VIS = 3.6;   // ١٤ ديسمبر: الكواكب كانت نقطة على الشاشة — التكبير في الوضع المضغوط عشان تبان أقراص
  function bodyRadius(b) {
    var r = dispRadius(b.radius_km);
    if (b.parent && byId[b.parent]) r = Math.min(r, dispRadius(byId[b.parent].radius_km) * 0.45);
    if (mode !== 'real' && b.id !== 'sun') r *= BODY_VIS;
    if (b.id === 'sun' && mode !== 'real') r *= 0.62;   // قرص الشمس أصغر شوية عشان يبان حجمه جنب عطارد
    return r;
  }
  var compressed = true;   // العرض الافتراضي مضغوط: كل الكواكب في كادر واحد — والوضع الحقيقي من زرار «المقياس»
  function dispDist(au) {
    if (mode === 'real') return 1.9 * au;
    if (compressed) return 1.25 * Math.pow(au, 0.62);
    return au;
  }
  function fitDistance(radiusWorld) {
    var vf = camera.fov * Math.PI / 180;
    var hf = 2 * Math.atan(Math.tan(vf / 2) * camera.aspect);
    var half = Math.min(vf, hf) / 2;
    return radiusWorld / Math.tan(half) * 1.12;
  }
  function solarFit() {
    var maxA = 0;
    BODIES.forEach(function (b) { if (!b.parent && b.a && b.a < 35 && b.a > maxA) maxA = b.a; });
    // الافتراضي: النظام الداخلي بس (عطارد → المريخ) عشان الأرض والمريخ يبانوا أقراص.
    // الكواكب الخارجية برة الكادر بالقصد — المستخدم يبعد بإصبعه ويشوفها.
    var target = compressed ? dispDist(1.52) : dispDist(2.9);
    return fitDistance(target * 0.95);
  }
  var bodyTexCache = {};
  // قطب الكرة: صفوف التكستشر بتتقارب في نقطة، فالبلوبات بتطلع خطوط إشعاعية (نجمة).
  // بنخلّي الصفوف القطبية متساوية أفقيًا، فالقطب يبقى قرص ناعم دوّار التماثل.
  function polarSmooth(c, frac) {
    try {
      var g = c.getContext('2d'), w = c.width, h = c.height;
      var band = Math.max(3, Math.round(h * frac));
      var img = g.getImageData(0, 0, w, h), d = img.data;
      for (var side = 0; side < 2; side++) {
        for (var k = 0; k < band; k++) {
          var y = side ? (h - 1 - k) : k;
          var wgt = 1 - k / band;
          var rr = 0, gg = 0, bb = 0, x, i, j;
          for (x = 0; x < w; x++) { i = (y * w + x) * 4; rr += d[i]; gg += d[i + 1]; bb += d[i + 2]; }
          rr /= w; gg /= w; bb /= w;
          for (x = 0; x < w; x++) {
            j = (y * w + x) * 4;
            d[j] = d[j] * (1 - wgt) + rr * wgt;
            d[j + 1] = d[j + 1] * (1 - wgt) + gg * wgt;
            d[j + 2] = d[j + 2] * (1 - wgt) + bb * wgt;
          }
        }
      }
      g.putImageData(img, 0, 0);
    } catch (e) { __lbErr('c2', e);}
  }
  function bodyTexture(col) {
    if (bodyTexCache[col]) return bodyTexCache[col];
    var c = document.createElement('canvas'); c.width = 256; c.height = 128;
    var x = c.getContext('2d');
    x.fillStyle = col; x.fillRect(0, 0, 256, 128);
    for (var i = 0; i < 900; i++) {
      var px = Math.random() * 256, py = Math.random() * 128, rr = 2 + Math.random() * 9;
      var a = 0.04 + Math.random() * 0.09;
      x.fillStyle = (Math.random() < 0.5 ? 'rgba(255,255,255,' : 'rgba(0,0,0,') + a.toFixed(2) + ')';
      x.beginPath(); x.arc(px, py, rr, 0, 6.2832); x.fill();
    }
    for (var k = 0; k < 44; k++) {
      var cx = Math.random() * 256, cy = Math.random() * 128, cr = 1.5 + Math.random() * 5;
      x.strokeStyle = 'rgba(0,0,0,0.16)'; x.lineWidth = 1;
      x.beginPath(); x.arc(cx, cy, cr, 0, 6.2832); x.stroke();
      x.fillStyle = 'rgba(255,255,255,0.05)';
      x.beginPath(); x.arc(cx, cy, cr * 0.8, 0, 6.2832); x.fill();
    }
    polarSmooth(c, 0.26);
    var t = new THREE.CanvasTexture(c);
    bodyTexCache[col] = t; return t;
  }
  var sunTex = null;
  function sunTexture() {
    if (sunTex) return sunTex;
    var c = document.createElement('canvas'); c.width = 256; c.height = 128;
    var x = c.getContext('2d');
    var g = x.createLinearGradient(0, 0, 0, 128);
    g.addColorStop(0, '#ffe9a8'); g.addColorStop(0.45, '#ffc247');
    g.addColorStop(0.75, '#ff9422'); g.addColorStop(1, '#f26a12');
    x.fillStyle = g; x.fillRect(0, 0, 256, 128);
    for (var i = 0; i < 220; i++) {
      var px = Math.random() * 256, py = Math.random() * 128, rr = 2 + Math.random() * 7;
      var rg = x.createRadialGradient(px, py, 0, px, py, rr);
      rg.addColorStop(0, 'rgba(255,255,225,0.5)'); rg.addColorStop(1, 'rgba(255,180,60,0)');
      x.fillStyle = rg; x.beginPath(); x.arc(px, py, rr, 0, 6.2832); x.fill();
    }
    // granulation: darker cells so the disc keeps detail when it is large on screen
    for (var g2 = 0; g2 < 1400; g2++) {
      var gx = Math.random() * 256, gy = Math.random() * 128, gr = 1 + Math.random() * 3.2;
      var dark = Math.random() < 0.62;
      x.fillStyle = dark ? 'rgba(150,62,4,' + (0.10 + Math.random() * 0.16).toFixed(2) + ')'
                         : 'rgba(255,246,200,' + (0.10 + Math.random() * 0.14).toFixed(2) + ')';
      x.beginPath(); x.arc(gx, gy, gr, 0, 6.2832); x.fill();
    }
    sunTex = new THREE.CanvasTexture(c);
    return sunTex;
  }
  function homeDist() { return mode === 'real' ? 78 : 15; }
  function satDist(b) {
    var par = byId[b.parent];
    if (!par) return 0.3;
    var rp = dispRadius(par.radius_km);
    var rs = bodyRadius(b);
    var step = 2.6 * rs + 0.10 * rp;
    if (b.parent === 'saturn') return rp * 2.45 + rs + step * (b._si || 0);
    return rp + rs + 0.40 * rp + step * (b._si || 0);
  }
  function moonDist() { return mode === 'real' ? Math.max(dispDist(0.00257), dispRadius(6371) * 2.6) : 0.30; }

  // قطب الكرة: كل خطوط الطول بتتقابل في نقطة، فالتكستشر بيعمل نجمة إشعاعية.
  // بنسدّ القبعة القطبية بلون الصف اللي عندها بدل الخطوط المتجمّعة.
  var TEX_MAX = 4096;
  var STARS_MAX = 1024;   // النجوم خلفية بس — ٣٨٤٠×١٩٢٠ كانت بتاكل fill rate على الفاضي  // الخرائط الحقيقية بتوصل ٤٠٩٦ — مفيش داعي نقصّها
  function capImg(img, url) {
    try {
      var w = img.width, h = img.height;
      var lim = /stars/i.test(url || '') ? STARS_MAX : TEX_MAX;
      if (!w || !h || (w <= lim && h <= lim)) return img;
      var k = lim / Math.max(w, h);
      var cc = document.createElement('canvas');
      cc.width = Math.max(1, Math.round(w * k)); cc.height = Math.max(1, Math.round(h * k));
      var gg = cc.getContext('2d');
      gg.imageSmoothingQuality = 'high';
      gg.drawImage(img, 0, 0, cc.width, cc.height);
      console.log('LBCON TEXCAP ' + (url || '') + ' ' + w + 'x' + h + ' -> ' + cc.width + 'x' + cc.height);
      return cc;
    } catch (e) { __lbErr('c3', e); return img; }
  }
  function polarFix(img, url) {
    if (/stars|sun\.webp/i.test(url || '')) return capImg(img, url);
    try {
      var w = img.width, h = img.height;
      if (!w || !h || Math.abs(w / h - 2) > 0.25) return capImg(img, url);
      // لو الكانفس متلوّث (getImageData بيرمي) منعملش حاجة — أحسن من إن التكستشر يقع
      var tst = document.createElement('canvas'); tst.width = 1; tst.height = 1;
      var tg = tst.getContext('2d'); tg.drawImage(img, 0, 0, 1, 1); tg.getImageData(0, 0, 1, 1);
      var c = document.createElement('canvas'); c.width = w; c.height = h;
      var g = c.getContext('2d'); g.drawImage(img, 0, 0);
      // شيلنا تمديد صفوف القطب: كان بيعمل شعاعات على شكل نجمة عند القطب.
      // التنعيم بقى في polarSmooth بعد الرسم، وهو أنضف.
      return c;
    } catch (e) { __lbErr('c4', e); return img; }
  }

  // تحميل تكستشر: محاولة تانية قبل الاستسلام، والفشل بيلوّن الكوكب اللي فشل بس.
  // الشكل القديم كان أول فشل بيقلب التطبيق كله على الصور — مستخدم عنده نت بطيء كان
  // بيشوف كل الكواكب كور سادة. دلوقتي onFail بيخص الكوكب، وtexFallback ما بيشتغلش
  // غير لما كل الأجسام تفشل (جهاز مش بيدعم التكستشر أصلًا).
  function loadTex(url, cb, onFail) {
    var tries = 0;
    function attempt() {
      var img = new Image();
      img.onload = function () {
        var cnv = polarFix(img, url);
        // خرائط الأقطاب: صفوف التكستشر بتتجمع في نقطة عند القطب، فالقطب بيطلع نجمة بيضاء بشعاعات.
        // نلطّف أول وآخر ٦٪ من الصفوف (زي ما بنعمل في الخرايط المولّدة) عشان القطب يبقى قرص ناعم.
        // الخريطة الحقيقية تفضل زي ما ناسا عملتها. الإسقاط نفسه بيجمع الصف الأخير في نقطة،
        // واللي كان بيعمل الشعاعات هو التصفية مش الإسقاط — فالتصفية هي اللي تتظبط (تحت).

        // تشخيص: هل الكانفس نفسه فيه لون، ولا بيتحوّل لأسود وقت الرفع على الـGPU؟
        try {
          if (cnv && cnv.getContext) {
            var g2 = cnv.getContext('2d');
            var px = g2.getImageData(Math.floor(cnv.width / 2), Math.floor(cnv.height / 2), 1, 1).data;
            console.log('LBCON TEXPX ' + url.split('/').pop() + ' ' + cnv.width + 'x' + cnv.height + ' ' + px[0] + ',' + px[1] + ',' + px[2]);
          } else {
            console.log('LBCON TEXPX ' + url.split('/').pop() + ' notcanvas ' + img.width + 'x' + img.height);
          }
        } catch (e) { __lbErr('c5', e); console.log('LBCON TEXPX ' + url.split('/').pop() + ' err ' + e.message); }
        var t = new THREE.Texture(cnv);
        if (THREE.SRGBColorSpace) t.colorSpace = THREE.SRGBColorSpace;
        // SwiftShader بيفشل في بناء الـmipmaps لتكستشرز كبيرة، والتكستشر بتطلع سودا.
        // بنستخدم LinearFilter بدون mipmaps وأنيسوتروبي ١ — نفس الشكل تقريبًا، وأخف بكتير.
        t.generateMipmaps = true;
        t.minFilter = THREE.LinearMipmapLinearFilter;
        t.magFilter = THREE.LinearFilter;
        t.anisotropy = (renderer && renderer.capabilities && renderer.capabilities.getMaxAnisotropy)
          ? Math.min(16, renderer.capabilities.getMaxAnisotropy()) : 4;
        t.needsUpdate = true;
        // تشخيص: نرفع التكستشر على طول ونسأل الـGL لو رفضها (نقص ذاكرة أو قيمة غلط).
        try {
          if (renderer && renderer.initTexture) renderer.initTexture(t);
          var gl2 = renderer.getContext();
          console.log('LBCON GLERR ' + url.split('/').pop() + ' ' + gl2.getError());
        } catch (e) { __lbErr('c6', e); console.log('LBCON GLERR ' + url.split('/').pop() + ' threw ' + e.message); }
        window.__texDone = (window.__texDone || 0) + 1;
        console.log('LBCON TEXDONE ' + url.split('/').pop() + ' n=' + window.__texDone + ' t=' + Math.round(performance.now()));
        cb(t);
      };
      img.onerror = function () {
        tries++;
        if (tries < 2) { setTimeout(attempt, 900); return; }
        texFail.push(url);
        console.log('LAMPBOOK_TEXFAIL ' + url + ' tries=' + tries);
        if (onFail) onFail();
        else if (texFail.length >= BODIES.length) texFallback();
      };
      img.src = url;
    }
    attempt();
  }

  function textureSelfTest() {
    try {
      var c2 = document.createElement('canvas');
      c2.width = 2; c2.height = 2;
      var g2 = c2.getContext('2d');
      g2.fillStyle = '#ffffff'; g2.fillRect(0, 0, 2, 2);
      var t2 = new THREE.Texture(c2); t2.needsUpdate = true;
      var rt = new THREE.WebGLRenderTarget(2, 2);
      var sc2 = new THREE.Scene();
      sc2.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.MeshBasicMaterial({ map: t2 })));
      var cam2 = new THREE.Camera();
      renderer.setRenderTarget(rt);
      renderer.render(sc2, cam2);
      var buf = new Uint8Array(4);
      renderer.readRenderTargetPixels(rt, 1, 1, 1, 1, buf);
      renderer.setRenderTarget(null);
      return { r: buf[0], g: buf[1], b: buf[2], a: buf[3] };
    } catch (e) { __lbErr('c7', e); return { err: String(e && e.message) }; }
  }

  function initGL() {
    if (renderer) return true;
    if (!window.THREE) return false;
    try {
      renderer = new THREE.WebGLRenderer({ canvas: cv, antialias: false, alpha: true, logarithmicDepthBuffer: true, powerPreference: 'high-performance' });
    } catch (e) { __lbErr('c8', e); return false; }
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.25));
    scene = new THREE.Scene();
    camera = new THREE.PerspectiveCamera(45, 1, 0.0015, 900);
    target = new THREE.Vector3();
    scene.add(new THREE.AmbientLight(0xffffff, LB_MODE === 'ambient' ? 1.0 : 0.30));
    scene.add(new THREE.HemisphereLight(0xffe9c4, 0x0b0a08, 0.22));
    var fill = new THREE.DirectionalLight(0xaec6ff, 0.10);
    fill.position.set(3, 2, -4);
    scene.add(fill);
    var rim = new THREE.DirectionalLight(0x9fc0ff, 0.22);
    rim.position.set(-4, 3, -6);
    scene.add(rim);
    sunLight = new THREE.PointLight(0xfff3d6, 3.8, 0, 0);
    scene.add(sunLight);

    texTest = textureSelfTest();
    console.log('LAMPBOOK_TEXTEST ' + JSON.stringify(texTest));
    if (texTest && texTest.r === 0 && texTest.g === 0 && texTest.b === 0) {
      texBroken = true;
      console.log('LAMPBOOK_TEXTEST_RESULT textures_not_supported_using_colours');
    } else {
      console.log('LAMPBOOK_TEXTEST_RESULT textures_ok');
    }

    loadTex('tex/stars.jpg', function (t) {
      var sg = new THREE.SphereGeometry(420, 64, 32);
      starSphere = new THREE.Mesh(sg, new THREE.MeshBasicMaterial({ map: t, side: THREE.BackSide, color: 0x22335a, transparent: true, opacity: 0.85 }));
      starSphere.rotation.y = 0.8;
      scene.add(starSphere);
    });

    var gc = document.createElement('canvas'); gc.width = gc.height = 256;
    var gg = gc.getContext('2d');
    var grd = gg.createRadialGradient(128, 128, 0, 128, 128, 128);
    grd.addColorStop(0, 'rgba(255,225,160,0.95)');
    grd.addColorStop(0.28, 'rgba(255,170,60,0.55)');
    grd.addColorStop(0.62, 'rgba(255,120,20,0.18)');
    grd.addColorStop(1, 'rgba(255,110,0,0)');
    gg.fillStyle = grd; gg.fillRect(0, 0, 256, 256);
    glow = new THREE.Sprite(new THREE.SpriteMaterial({
      map: new THREE.CanvasTexture(gc), blending: THREE.AdditiveBlending,
      transparent: true, depthWrite: false, opacity: 0.6
    }));
    scene.add(glow);

    var _tb0 = performance.now();
    buildScene();
    var _tb1 = performance.now();
    bindInput();
    resize();
    var _tb2 = performance.now();
    console.log('LBCON BOOTBREAK scene_ms=' + Math.round(_tb1 - _tb0) + ' input+resize_ms=' + Math.round(_tb2 - _tb1) +
      ' to_scene_ms=' + Math.round(_tb0 - (window.__lbT0 || 0)));
    setTimeout(function () {
      try {
        var _e = null; for (var _i = 0; _i < meshes.length; _i++) { if (meshes[_i].userData.id === 'earth') { _e = meshes[_i]; break; } }
        var _gl = document.getElementById('gl'), _st = document.getElementById('stage');
        var _gr = _gl ? _gl.getBoundingClientRect() : null, _sr = _st ? _st.getBoundingClientRect() : null;
        console.log('LBCON DBG build=' + (window.__lbBuild || '?') +
          ' renderer=' + renderer.domElement.width + 'x' + renderer.domElement.height +
          ' cssCanvas=' + (_gr ? Math.round(_gr.width) + 'x' + Math.round(_gr.height) + '@' + Math.round(_gr.top) : '?') +
          ' stage=' + (_sr ? Math.round(_sr.width) + 'x' + Math.round(_sr.height) + '@' + Math.round(_sr.top) : '?') +
          ' aspect=' + camera.aspect.toFixed(3) +
          ' earth=' + (_e ? (('inScene:' + (_e.parent && _e.parent.parent === scene)) + ' geoR=' + _e.geometry.parameters.radius.toFixed(3) +
            ' scale=' + _e.scale.x.toFixed(2) + ' vis=' + _e.visible + ' mat=' + _e.material.type +
            ' op=' + (_e.material.opacity != null ? _e.material.opacity : '-') + ' map=' + (_e.material.map ? 1 : 0)) : 'notfound') +
          ' camR=' + camR.toFixed(2) + ' near=' + camera.near.toFixed(4) + ' far=' + Math.round(camera.far) +
          ' calls=' + renderer.info.render.calls + ' tris=' + renderer.info.render.triangles);
      } catch (err) { __lbErr('c9', err); console.log('LBCON DBG error ' + err); }
    }, 12000);
    setTimeout(function () { window.__wantMeasure = 1; window.__measured = 0; window.__wantStress = 1; }, 21000);
    // عدّاد الاستثناءات المكتومة على الشاشة: صفر معناه مفيش حاجة بتفشل في صمت
    setTimeout(function () {
      try {
        var a = document.getElementById('approx');
        if (a) a.textContent += ' · استثناءات مكتومة: ' + (window.__lbSwallowed | 0);
        console.log('LBCON SWALLOWED total=' + (window.__lbSwallowed | 0) + ' list=' + JSON.stringify(window.__lbErrList));
      } catch (e) { __lbErr('paint-swallowed', e); }
    }, 23000);
    return true;
  }

  function clearScene() {
    var lb = document.getElementById('labels');
    if (lb) lb.innerHTML = '';
    starLabels = [];
    for (var ci = scene.children.length - 1; ci >= 0; ci--) {
      var o = scene.children[ci];
      if (o.isLight || o === glow || o === starSphere) continue;
      scene.remove(o);
      if (o.geometry) o.geometry.dispose();
      if (o.material && o.material.dispose) o.material.dispose();
    }
    meshes = []; pivots = {}; orbitLines = [];
    deepSprites = []; deepClouds = []; deepLabels = []; galSprites = []; galGlows = [];
    starPoints = null; cosmoSun = null; belt = null; saturnRing = null; ringMats = []; cmbMesh = null;
  }


  // procedural photosphere: 3D noise, so there is no UV pole to pinch (an equirect photo always streaks at the poles)
  function makeSunMaterial() {
    return new THREE.ShaderMaterial({
      uniforms: { uTime: { value: 0 } },
      vertexShader: [
        '#include <common>',
        '#include <logdepthbuf_pars_vertex>',
        'varying vec3 vN; varying vec3 vV;',
        'void main(){',
        '  vec4 wp = modelMatrix * vec4(position, 1.0);',
        '  vN = normalize(mat3(modelMatrix) * normal);',
        '  vV = normalize(cameraPosition - wp.xyz);',
        '  gl_Position = projectionMatrix * viewMatrix * wp;',
        '  #include <logdepthbuf_vertex>',
        '}'
      ].join('\n'),
      fragmentShader: [
        '#include <common>',
        '#include <logdepthbuf_pars_fragment>',
        'uniform float uTime;',
        'varying vec3 vN; varying vec3 vV;',
        'float hash(vec3 p){ p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3)); p *= 17.0;',
        '  return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }',
        'float vnoise(vec3 x){',
        '  vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);',
        '  return mix(mix(mix(hash(i), hash(i + vec3(1.0,0.0,0.0)), f.x),',
        '                 mix(hash(i + vec3(0.0,1.0,0.0)), hash(i + vec3(1.0,1.0,0.0)), f.x), f.y),',
        '             mix(mix(hash(i + vec3(0.0,0.0,1.0)), hash(i + vec3(1.0,0.0,1.0)), f.x),',
        '                 mix(hash(i + vec3(0.0,1.0,1.0)), hash(i + vec3(1.0,1.0,1.0)), f.x), f.y), f.z);',
        '}',
        'float fbm(vec3 p){ float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vnoise(p); p *= 2.03; a *= 0.5; } return s; }',
        'void main(){',
        '  #include <logdepthbuf_fragment>',
        '  vec3 n = normalize(vN);',
        '  float mu = clamp(dot(n, normalize(vV)), 0.0, 1.0);',
        '  float limb = pow(1.0 - mu, 1.7);',
        '  vec3 c = mix(vec3(1.0, 0.97, 0.84), vec3(1.0, 0.52, 0.13), limb);',
        '  float g = fbm(n * 46.0 + vec3(0.0, uTime * 0.05, uTime * 0.02));',
        '  c *= 0.80 + 0.44 * g;',
        '  float sp = 0.0;',
        '  sp += smoothstep(0.13, 0.03, distance(n, normalize(vec3(0.55, 0.62, 0.56))));',
        '  sp += smoothstep(0.10, 0.02, distance(n, normalize(vec3(-0.62, -0.35, 0.70))));',
        '  sp += smoothstep(0.08, 0.02, distance(n, normalize(vec3(0.15, -0.75, -0.64))));',
        '  c *= 1.0 - 0.40 * clamp(sp, 0.0, 1.0);',
        '  gl_FragColor = vec4(c, 1.0);',
        '}'
      ].join('\n')
    });
  }

  
  /* diagnostic modes: #basic draws the bodies unlit (texture only), #ambient adds a flat light */
  var LB_MODE = (location.hash || '').replace('#', '') || 'perf';
  console.log('[MODE] ' + LB_MODE);

  // مادة جسم: تكستشر × (ambient + diffuse) باتجاه الشمس. بتشتغل على SwiftShader
  // عكس MeshStandardMaterial اللي كانت بترسم أسود هنا.
  // اختبار مؤقت: تكستشر الأرض بس. لو ظهرت، السبب ميزانية ذاكرة تكستشر على SwiftShader.
  var ONLY_EARTH_TEX = false;
  // الشكل الأول: الكواكب بمادة مش منوّرة (الخريطة زي ما هي، بدون شادر). الشادر يرجع بعدين.
  var USE_BASIC_BODIES = true;
  var BODY_VS = [
    'varying vec2 vUv; varying vec3 vN; varying vec3 vW;',
    'void main(){',
    '  vUv = uv;',
    '  vN = normalize(mat3(modelMatrix) * normal);',
    '  vec4 wp = modelMatrix * vec4(position, 1.0);',
    '  vW = wp.xyz;',
    '  gl_Position = projectionMatrix * viewMatrix * wp;',
    '}'
  ].join('\n');
  var BODY_FS = [
    'uniform sampler2D uMap; uniform float uAmb; uniform float uHas;',
    'varying vec2 vUv; varying vec3 vN; varying vec3 vW;',
    'void main(){',
    '  vec3 c = texture2D(uMap, vUv).rgb;',
    // الضوء الحقيقي جاي من الشمس في المركز، بس الكاميرا فوق مستوى المدارات فإحنا بنشوف الجانب الليلي.
    // بنمزج اتجاه الشمس مع اتجاه الكاميرا: الكوكب يبان منوّر من ناحية المشاهد، ويفضل فيه خط نهار/ليل واضح.
    '  vec3 Lsun = normalize(-vW);',
    '  vec3 V = normalize(cameraPosition - vW);',
    '  vec3 L = normalize(Lsun * 0.5 + V * 0.85);',
    '  float d = 0.5 + 0.5 * max(0.0, dot(normalize(vN), L));',   // half-Lambert: حد نهاري ناعم من غير جانب أسود
    '  gl_FragColor = vec4(c * (uAmb + 0.85 * d), 1.0);',
    '}'
  ].join('\n');
  var _whiteTex = null;
  function WHITE_TEX() {
    if (!_whiteTex) {
      var c = document.createElement('canvas'); c.width = 2; c.height = 2;
      var g = c.getContext('2d'); g.fillStyle = '#cfcfd4'; g.fillRect(0, 0, 2, 2);
      _whiteTex = new THREE.CanvasTexture(c);
    }
    return _whiteTex;
  }
  function makeBodyShader(map) {
    return new THREE.ShaderMaterial({
      uniforms: { uMap: { value: map || WHITE_TEX() }, uAmb: { value: 0.28 }, uHas: { value: 0 } },
      vertexShader: BODY_VS,
      fragmentShader: BODY_FS
    });
  }
  // مادة الـBasic مش فيها bumpMap ولا normalMap في الـuniforms بتاعتها. لو حطينا فيها
  // bumpMap، three بيرمي TypeError جوه refreshMaterialUniforms قبل ما يرسم الجسم،
  // والنتيجة جسم أسود كل فريم. فبنسأل المادة الأول: بتدعم الخرائط دي ولا لأ؟
  function matReliefOK(mat) {
    return !!(mat && !mat.isMeshBasicMaterial && !mat.isShaderMaterial &&
      (mat.isMeshStandardMaterial || mat.isMeshPhysicalMaterial || mat.isMeshPhongMaterial ||
       mat.isMeshLambertMaterial || mat.isMeshToonMaterial));
  }

  function setBodyMap(material, tex) {
    if (!material || !material.uniforms) return;
    material.uniforms.uMap.value = tex || WHITE_TEX();
    material.uniforms.uHas.value = 1;
  }

  var _bootSplitDone = false;
  function buildScene() {
    clearScene();
    if (glow) glow.visible = true;
    if (starSphere) starSphere.visible = true;
    var _orbitPts = [], _orbitPtsOuter = [];
    // المدارات تُحسب لكل الأجسام أولًا: حساب نقاط بس، من غير أي شغل على كرت الشاشة.
    BODIES.forEach(function (b) {
      if (b.a > 0 && !b.parent) {
        var pts = [], n = 128, R = dispDist(b.a);
        for (var i = 0; i <= n; i++) {
          var t = i / n * Math.PI * 2;
          pts.push(new THREE.Vector3(Math.cos(t) * R, 0, Math.sin(t) * R));
        }
        for (var _q = 0; _q < pts.length - 1; _q++) {
          if (b.a <= 1.6) _orbitPts.push(pts[_q], pts[_q + 1]);
          else _orbitPtsOuter.push(pts[_q], pts[_q + 1]);
        }
      }
    });
    var _buildBody = function (b) {
      var r = bodyRadius(b);
      var baseCol = new THREE.Color(b.col || '#888888');
      var tint = baseCol.clone().lerp(new THREE.Color(0xffffff), 0.6);
      var mat = b.id === 'sun'
        ? new THREE.MeshBasicMaterial({ color: tint })
        : makeBodyShader(null);   // شيدر بسيط بإضاءة الشمس: نهار/ليل حقيقي من غير نظام إضاءة three.js
      var geo = new THREE.SphereGeometry(r, b.id === 'sun' ? 64 : 48, b.id === 'sun' ? 32 : 32);
      var m = new THREE.Mesh(geo, mat);
      m.userData.id = b.id;
      if (b.id === 'sun') { sunMat = makeSunMaterial(); m.material = sunMat; }
      var pivot = new THREE.Object3D();
      pivot.rotation.z = (b.tilt || 0) * Math.PI / 180;
      pivot.add(m);
      // الهالة بتترسم للأجسام الكبيرة بس: كل هالة draw call لوحدها، و٢٢ هالة كانوا تلت الفريم
      var GLOW_BODIES = { jupiter: 1, saturn: 1, earth: 1 };
      if (b.id !== 'sun' && GLOW_BODIES[b.id]) {
        var hasAir = (b.id === 'venus' || b.id === 'earth' || b.id === 'mars' || b.id === 'jupiter' ||
                      b.id === 'saturn' || b.id === 'uranus' || b.id === 'neptune' || b.id === 'titan');
        var bglow = new THREE.Sprite(new THREE.SpriteMaterial({
          map: haloTexture(), color: baseCol, transparent: true, opacity: hasAir ? 0.30 : 0.26,
          depthWrite: false, blending: THREE.AdditiveBlending
        }));
        bglow.scale.set(r * (hasAir ? 2.05 : 1.95), r * (hasAir ? 2.05 : 1.95), 1);
        bglow.userData.bodyGlow = true;
        pivot.add(bglow);
      }
      if (b.id === 'saturn') {
        var sbc = document.createElement('canvas'); sbc.width = 64; sbc.height = 256;
        var sbx = sbc.getContext('2d');
        var bg = sbx.createLinearGradient(0, 92, 0, 164);
        bg.addColorStop(0, 'rgba(0,0,0,0)');
        bg.addColorStop(0.34, 'rgba(0,0,0,0.44)');
        bg.addColorStop(0.66, 'rgba(0,0,0,0.44)');
        bg.addColorStop(1, 'rgba(0,0,0,0)');
        sbx.fillStyle = bg; sbx.fillRect(0, 92, 64, 72);
        var sbm = new THREE.Mesh(new THREE.SphereGeometry(r * 1.004, 48, 32),
          new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(sbc), transparent: true, depthWrite: false }));
        pivot.add(sbm);
      }
      scene.add(pivot);
      pivots[b.id] = pivot;
      meshes.push(m);
      if (b.id === 'sun' && !texBroken && !sunMat) {
        sunDisc = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.ShaderMaterial({
          uniforms: {
            uMap: { value: null }, uHas: { value: 0 },
            uTint: { value: new THREE.Color(0xffe6c4) }
          },
          vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }',
          fragmentShader: [
            'uniform sampler2D uMap; uniform float uHas; uniform vec3 uTint; varying vec2 vUv;',
            'void main(){',
            '  float r = length(vUv - 0.5) * 2.0;',
            '  vec3 base = (uHas > 0.5) ? texture2D(uMap, vUv).rgb : vec3(1.0);',
            '  vec3 c = pow(max(base, vec3(0.0)), vec3(0.92)) * uTint * 1.10;',
            '  float limb = smoothstep(0.74, 1.0, r);',
            '  c += vec3(1.0, 0.86, 0.62) * limb * 0.35;',
            '  float edge = smoothstep(0.90, 0.995, r);',   // replace the noisy photo limb with a clean bright ring
            '  c = mix(c, vec3(1.0, 0.90, 0.70) * 1.05, edge * 0.85);',
            '  float a = 1.0 - smoothstep(0.962, 1.0, r);',
            '  gl_FragColor = vec4(c, a);',
            '}'
          ].join('\n'),
          transparent: true, depthWrite: false
        }));
        sunDisc.renderOrder = 3;
        scene.add(sunDisc);
        loadTex('tex/sun.webp', function (t) {
          sunDisc.material.uniforms.uMap.value = t;
          sunDisc.material.uniforms.uHas.value = 1;
        });
      }
      if (b.id === 'sun') {
        if (!sunMat) { mat.map = sunTexture(); mat.color.set(0xffffff); mat.needsUpdate = true; }
      } else if (b.tex && !texBroken && (ONLY_EARTH_TEX ? b.id === 'earth' : true)) {
        (function (mesh, material, body) {
          loadTex(body.tex, function (t) {
            // مؤقتًا: مادة مش منوّرة بنفس الخريطة — الشكل الأول، والشادر بعده.
            if (USE_BASIC_BODIES) {
              var bm = new THREE.MeshBasicMaterial({ map: t, color: 0xffffff });
              // قطب الكرة بيقرا صف واحد بيتسحب شعاعيًا. بنحصر v بعيد عن ٠ و١
              // عشان القطب يقرا حلقة بكسل حقيقية بدل النقطة المفردة.
              bm.onBeforeCompile = function (sh) {
                sh.fragmentShader = sh.fragmentShader.replace(
                  '#include <map_fragment>',
                  'vec2 _uv = clamp(vMapUv, vec2(0.002, 0.002), vec2(0.998, 0.998));\n' +
                  'vec4 sampledDiffuseColor = texture2D( map, _uv );\n' +
                  'diffuseColor *= sampledDiffuseColor;'
                );
              };
              mesh.material = bm;
              mesh.material.needsUpdate = true;
              return;
            }
            material.map = t; setBodyMap(material, t);
            // الكوكب يضيء بتكستشره: الجانب الليلي ميبقاش أسود، والقرص يبان من أول لحظة
            if (material.emissiveMap !== undefined) { material.emissiveMap = t; material.emissive.setHex(0xffffff); material.emissiveIntensity = 0.62; }
            material.needsUpdate = true; mesh.userData.loTex = t;
            var bf = BUMP[body.id];
            if (bf && matReliefOK(material)) { material.bumpMap = t; material.bumpScale = r * bf; material.needsUpdate = true; }
          }, function () {
            // الكوكب ده لوحده بيرجع للون السادة؛ الباقي بيفضل بتكستشره
            material.map = bodyTexture(body.col || '#888888'); setBodyMap(material, material.map);
            material.bumpMap = null;
            material.needsUpdate = true;
          });
        })(m, mat, b);
      } else {
        mat.map = bodyTexture(b.col || '#888888');
        mat.needsUpdate = true;
      }
    };
    // أول فريم: الشمس بس. الباقي يتبني بعد ما الشاشة تظهر للمستخدم.
    _buildBody(byId.sun);
    // المدارات في عنصرين: الداخلي (عطارد→المريخ) والخارجي — الخارجي بيظهر بس لما تبعد
    if (_orbitPts.length) {
      var _og = new THREE.BufferGeometry().setFromPoints(_orbitPts);
      var _ol = new THREE.LineSegments(_og, new THREE.LineBasicMaterial({ color: 0x6d86d6, transparent: true, opacity: 0.5 }));
      scene.add(_ol);
      orbitLines.push(_ol);
    }
    if (_orbitPtsOuter.length) {
      var _og2 = new THREE.BufferGeometry().setFromPoints(_orbitPtsOuter);
      orbitOuter = new THREE.LineSegments(_og2, new THREE.LineBasicMaterial({ color: 0x5a6fae, transparent: true, opacity: 0.35 }));
      scene.add(orbitOuter);
      orbitLines.push(orbitOuter);
    }

    // الـ22 جسم الباقيين بعد أول فريم: المستخدم يشوف المشهد بدل شاشة تحميل، والبناء يكمل تحته
    if (!_bootSplitDone) {
      _bootSplitDone = true;
      setTimeout(function () {
        var _tr = performance.now();
        BODIES.forEach(function (b) { if (b.id !== 'sun') _buildBody(b); });
        console.log('LBCON RESTBUILD ms=' + Math.round(performance.now() - _tr));
      }, 30);
    } else {
      // إعادة بناء بعد أول مرة (تغيير تاب/وضع): كل الأجسام فورًا زي الأول
      BODIES.forEach(function (b) { if (b.id !== 'sun') _buildBody(b); });
    }

    var sr = bodyRadius(byId.saturn);
    ringMats = [];
    saturnRing = new THREE.Group();
    // procedural ring: many thin annuli, real gaps (Cassini, Encke), no texture file
    function ringDensity(t) {           // t = radius in Saturn radii
      if (t < 1.24) return 0;
      if (t < 1.53) return 0.22;        // C ring
      if (t < 1.95) return 0.74;        // B ring
      if (t < 2.03) return 0.05;        // Cassini division
      if (t < 2.21) return 0.50;        // A ring
      if (t < 2.235) return 0.06;       // Encke gap
      if (t < 2.27) return 0.46;        // A ring outer
      if (t < 2.32) return 0.02;        // Roche division
      return 0.20;                      // F ring
    }
    // one mesh, radial UVs, procedural canvas banding (no image file)
    var r0 = 1.24, r1 = 2.35, RTW = 512;
    var rcv = document.createElement('canvas'); rcv.width = RTW; rcv.height = 4;
    var rx = rcv.getContext('2d');
    var seedR = 7331;
    for (var px = 0; px < RTW; px++) {
      var t = r0 + (r1 - r0) * (px / RTW);
      var dens = ringDensity(t);
      seedR = (seedR * 1103515245 + 12345) % 2147483648;
      var jit = ((seedR / 2147483648) - 0.5) * 0.14;
      var op = Math.max(0, Math.min(0.52, dens * 0.50 + jit));
      var warm = 0.62 + 0.10 * Math.sin(px * 0.055);
      var rr = Math.round(255 * (0.98 + 0.02 * warm));
      var gg2 = Math.round(255 * (0.84 + 0.04 * warm));
      var bb = Math.round(255 * (0.60 + 0.03 * warm));
      rx.fillStyle = 'rgba(' + rr + ',' + gg2 + ',' + bb + ',' + op.toFixed(3) + ')';
      rx.fillRect(px, 0, 1, 4);
    }
    var ringTex = new THREE.CanvasTexture(rcv);
    ringTex.minFilter = THREE.LinearFilter; ringTex.magFilter = THREE.LinearFilter;
    var rg2 = new THREE.RingGeometry(sr * r0, sr * r1, 160, 1);
    var pos = rg2.attributes.position, uv = rg2.attributes.uv;
    for (var vi = 0; vi < pos.count; vi++) {
      var vx = pos.getX(vi), vy = pos.getY(vi);
      var rad = Math.sqrt(vx * vx + vy * vy);
      uv.setXY(vi, (rad - sr * r0) / (sr * (r1 - r0)), 0.5);
    }
    uv.needsUpdate = true;
    var ringMesh = new THREE.Mesh(rg2, new THREE.MeshBasicMaterial({
      map: ringTex, transparent: true, side: THREE.DoubleSide, depthWrite: false
    }));
    ringMesh.rotation.x = -Math.PI / 2;
    saturnRing.add(ringMesh);
    var shadowGrp = new THREE.Group();
    shadowGrp.rotation.x = -Math.PI / 2;
    var hg = new THREE.RingGeometry(sr * 1.02, sr * 2.35, 160, 1, 0, Math.PI);
    var hm = new THREE.MeshBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.20, side: THREE.DoubleSide, depthWrite: false });
    var hmesh = new THREE.Mesh(hg, hm);
    shadowGrp.add(hmesh);
    saturnRing.add(shadowGrp);
    ringMats = [shadowGrp];
    if (pivots.saturn) pivots.saturn.add(saturnRing);

    var bIn = dispDist(1.9), bOut = dispDist(4.3), N = 900, pos = new Float32Array(N * 3);
    var seed = 12345;
    function rnd() { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; }
    for (var i = 0; i < N; i++) {
      var a = rnd() * Math.PI * 2, rr = bIn + rnd() * (bOut - bIn);
      pos[i * 3] = Math.cos(a) * rr;
      pos[i * 3 + 1] = (rnd() - 0.5) * (bOut - bIn) * 0.05;
      pos[i * 3 + 2] = Math.sin(a) * rr;
    }
    var bg = new THREE.BufferGeometry();
    bg.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    belt = new THREE.Points(bg, new THREE.PointsMaterial({
      color: 0xb9a888, size: mode === 'real' ? 0.035 : 0.014, sizeAttenuation: true,
      transparent: true, opacity: 0.55, depthWrite: false
    }));
    scene.add(belt);

    if (glow) {
      glow.scale.set(dispRadius(byId.sun.radius_km) * 3.5, dispRadius(byId.sun.radius_km) * 3.5, 1);
      if (!glow.userData.corona) {
        glow.userData.corona = true;
        var kids = [];
        [[0.17, 0xffd2a0, 0.50, 0.50], [0.30, 0xff9a4a, 0.22, 0.22], [2.4, 0xffb35c, 0.30, 0], [4.2, 0xff8a3a, 0.18, 0], [7.0, 0xff6a22, 0.10, 0]].forEach(function (L) {
          var cs = new THREE.Sprite(new THREE.SpriteMaterial({
            map: glowTexture(), color: L[1], transparent: true, opacity: L[2],
            depthWrite: false, blending: THREE.AdditiveBlending
          }));
          cs.scale.set(L[0], L[0], 1);
          cs.userData.baseOp = L[2];
          cs.userData.floorOp = L[3] || 0;
          glow.add(cs); kids.push(cs);
        });
        glow.userData.coronaKids = kids;
      }
    }
    updateModeLabel();
  }

  var AR_STAR = {
    'Proxima Centauri': 'بروكسيما القنطور',
    'Rigil Kentaurus': 'رجل القنطور',
    'Toliman': 'توليمان',
    "Barnard's Star": 'نجم برنارد',
    'Wolf 359': 'وولف ٣٥٩',
    'Lalande 21185': 'لالاند ٢١١٨٥',
    'Sirius': 'الشعرى اليمانية', 'Sirius A': 'الشعرى اليمانية أ', 'Sirius B': 'الشعرى اليمانية ب',
    'Procyon A': 'الشعرى الشامية أ', 'Procyon B': 'الشعرى الشامية ب', 'Altair': 'النسر الواقع',
    'Epsilon Eridani': 'إبسلون النهر',
    'Tau Ceti': 'تاو قيطس',
    "Teegarden's Star": 'نجم تيجاردن',
    'Epsilon Indi': 'إبسلون الهندي',
    '61 Cygni': '٦١ الدجاجة',
    'Procyon': 'الشعرى الشامية',
    'Altair': 'النسر الواقع',
    'Ross 128': 'روس ١٢٨',
    'Ross 154': 'روس ١٥٤',
    "Luyten's Star": 'نجم لويتن',
    "Kapteyn's Star": 'نجم كابتين',
    'Lacaille 9352': 'لاكاي ٩٣٥٢',
    'Kruger 60': 'كروجر ٦٠',
    'Groombridge 1618': 'جرومبريدج ١٦١٨',
    'Struve 2398': 'ستروفه ٢٣٩٨',
    'Gliese 1': 'جليز ١',
    'EZ Aquarii': 'EZ الدلو',
    'YZ Ceti': 'YZ قيطس',
    'DX Cancri': 'DX السرطان'
  };
  var AR_CONS = {
    'Andromeda': 'المرأة المسلسلة', 'Triangulum': 'المثلث', 'Virgo': 'العذراء', 'Capricornus': 'الجدي', 'Triangulum Australe': 'المثلث الجنوبي', 'Corvus': 'الغراب', 'Crater': 'الباطية', 'Lupus': 'السبع', 'Hydrus': 'الحية المائية', 'Pictor': 'الرسام', 'Sextans': 'السدس', 'Antlia': 'مضخة الهواء', 'Pyxis': 'البوصلة', 'Crux': 'الصليب الجنوبي',
    'Ursa Major': 'الدب الأكبر', 'Canes Venatici': 'السلوقيان', 'Orion': 'الجبار',
    'Taurus': 'الثور', 'Centaurus': 'القنطور', 'Eridanus': 'النهر', 'Cetus': 'قيطس',
    'Indus': 'الهندي', 'Cygnus': 'الدجاجة', 'Canis Major': 'الكلب الأكبر',
    'Canis Minor': 'الكلب الأصغر', 'Aquila': 'العقاب', 'Dorado': 'أبو سيف', 'Dorado/Mensa': 'أبو سيف/الجبل',
    'Mensa': 'الجبل', 'Tucana': 'الطوقان', 'Ophiuchus': 'الحوّاء', 'Serpens': 'الحية',
    'Libra': 'الميزان', 'Aquarius': 'الدلو', 'Pisces': 'الحوت', 'Aries': 'الحمل',
    'Cancer': 'السرطان', 'Leo': 'الأسد', 'Gemini': 'التوأمان', 'Bootes': 'العوّاء',
    'Hercules': 'الجاثي', 'Draco': 'التنين', 'Cepheus': 'قيفاوس',
    'Cassiopeia': 'ذات الكرسي', 'Pegasus': 'الفرس المجنح', 'Hydra': 'الشجاع',
    'Pavo': 'الطاووس', 'Grus': 'الكركي', 'Phoenix': 'العنقاء', 'Sculptor': 'النحات',
    'Fornax': 'الكور', 'Lepus': 'الأرنب', 'Monoceros': 'وحيد القرن', 'Vela': 'الشراع',
    'Carina': 'القاعدة', 'Puppis': 'الكوثل', 'Columba': 'الحمامة', 'Caelum': 'الإزميل',
    'Horologium': 'الساعة', 'Reticulum': 'الشبكة', 'Octans': 'الثمن',
    'Apus': 'طائر الفردوس', 'Chamaeleon': 'الحرباء', 'Volans': 'السمكة الطائرة',
    'Musca': 'الذبابة', 'Circinus': 'البوصلة', 'Norma': 'المسطرة', 'Ara': 'المذبح',
    'Telescopium': 'المقراب', 'Scutum': 'الترس', 'Vulpecula': 'الثعلب',
    'Delphinus': 'الدلفين', 'Sagitta': 'السهم', 'Lacerta': 'السحلية', 'Lynx': 'الوشق',
    'Coma Berenices': 'الهالة', 'Camelopardalis': 'الزرافة', 'Auriga': 'ممسك الأعنة',
    'Perseus': 'حامل رأس الغول', 'Piscis Austrinus': 'الحوت الجنوبي',
    'Microscopium': 'المجهر', 'Sagittarius': 'الرامي', 'Scorpius': 'العقرب',
    'Lyra': 'القيثارة', 'Corona Borealis': 'الإكليل الشمالي', 'Equuleus': 'قطعة الفرس',
    'Antlia': 'مضخة الهواء', 'Pyxis': 'البوصلة', 'Sextans': 'السدس', 'Crux': 'الصليب الجنوبي'
  };
  var ABBR = {And:'Andromeda',Ant:'Antlia',Aps:'Apus',Aqr:'Aquarius',Aql:'Aquila',Ara:'Ara',Ari:'Aries',Aur:'Auriga',Boo:'Bootes',Cae:'Caelum',Cam:'Camelopardalis',Cnc:'Cancer',CVn:'Canes Venatici',CMa:'Canis Major',CMi:'Canis Minor',Cap:'Capricornus',Car:'Carina',Cas:'Cassiopeia',Cen:'Centaurus',Cep:'Cepheus',Cet:'Cetus',Cha:'Chamaeleon',Cir:'Circinus',Col:'Columba',Com:'Coma Berenices',CrA:'Corona Australis',CrB:'Corona Borealis',Crv:'Corvus',Crt:'Crater',Cru:'Crux',Cyg:'Cygnus',Del:'Delphinus',Dor:'Dorado',Dra:'Draco',Equ:'Equuleus',Eri:'Eridanus',For:'Fornax',Gem:'Gemini',Gru:'Grus',Her:'Hercules',Hor:'Horologium',Hya:'Hydra',Hyi:'Hydrus',Ind:'Indus',Lac:'Lacerta',Leo:'Leo',LMi:'Leo Minor',Lep:'Lepus',Lib:'Libra',Lup:'Lupus',Lyn:'Lynx',Lyr:'Lyra',Men:'Mensa',Mic:'Microscopium',Mon:'Monoceros',Mus:'Musca',Nor:'Norma',Oct:'Octans',Oph:'Ophiuchus',Ori:'Orion',Pav:'Pavo',Peg:'Pegasus',Per:'Perseus',Phe:'Phoenix',Pic:'Pictor',Psc:'Pisces',PsA:'Piscis Austrinus',Pup:'Puppis',Pyx:'Pyxis',Ret:'Reticulum',Sge:'Sagitta',Sgr:'Sagittarius',Sco:'Scorpius',Scl:'Sculptor',Sct:'Scutum',Ser:'Serpens',Sex:'Sextans',Tau:'Taurus',Tel:'Telescopium',Tri:'Triangulum',TrA:'Triangulum Australe',Tuc:'Tucana',UMa:'Ursa Major',UMi:'Ursa Minor',Vel:'Vela',Vir:'Virgo',Vol:'Volans',Vul:'Vulpecula'};
  function starName(st) {
    var m = (D.starnames || {})[st.n];
    if (m && m[0]) return m[0] + ' (' + m[1] + ')';
    if (m && m[1]) return m[1] + ' (من غير اسم عربي تقليدي)';
    return AR_STAR[st.n] ? (AR_STAR[st.n] + ' (' + st.n + ')') : st.n + ' (من غير اسم عربي تقليدي)';
  }
  function starShort(st) {
    var m = (D.starnames || {})[st.n];
    if (m && m[0]) return m[0];
    return (m && m[1]) ? m[1] : st.n;
  }
  function consName(c) {
    if (!c) return '';
    if (c === 'Dorado/Mensa') return 'أبو سيف والجبل (Dorado/Mensa)';
    if ((D.consts || {})[c]) return D.consts[c] + ' (' + (ABBR[c] || c) + ')';
    var full = ABBR[c] || c;
    var ar1 = AR_CONS[full];
    return ar1 ? (ar1 + ' (' + full + ')') : full;
  }

  var haloTex = null;
  function haloTexture() {
    if (haloTex) return haloTex;
    var hc = document.createElement('canvas'); hc.width = hc.height = 128;
    var hx = hc.getContext('2d');
    var hr = hx.createRadialGradient(64, 64, 0, 64, 64, 64);
    hr.addColorStop(0, 'rgba(255,255,255,0)');
    hr.addColorStop(0.40, 'rgba(255,255,255,0)');
    hr.addColorStop(0.60, 'rgba(255,255,255,0.45)');
    hr.addColorStop(0.80, 'rgba(255,255,255,0.16)');
    hr.addColorStop(1, 'rgba(255,255,255,0)');
    hx.fillStyle = hr; hx.fillRect(0, 0, 128, 128);
    haloTex = new THREE.CanvasTexture(hc);
    return haloTex;
  }

  function glowTexture() {
    if (glowTex) return glowTex;
    var sc = document.createElement('canvas'); sc.width = sc.height = 64;
    var sx = sc.getContext('2d');
    var rg = sx.createRadialGradient(32, 32, 0, 32, 32, 32);
    rg.addColorStop(0, 'rgba(255,255,255,1)');
    rg.addColorStop(0.25, 'rgba(255,246,214,0.92)');
    rg.addColorStop(0.55, 'rgba(255,226,160,0.30)');
    rg.addColorStop(1, 'rgba(255,210,120,0)');
    sx.fillStyle = rg; sx.fillRect(0, 0, 64, 64);
    glowTex = new THREE.CanvasTexture(sc);
    return glowTex;
  }

  function bgStars(n, r) {
    var pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
    for (var i = 0; i < n; i++) {
      var u = Math.random() * 2 - 1, th = Math.random() * 6.2832, sq = Math.sqrt(1 - u * u);
      var d = r * (0.35 + Math.random() * 0.65);
      pos[i * 3] = d * sq * Math.cos(th);
      pos[i * 3 + 1] = d * u;
      pos[i * 3 + 2] = d * sq * Math.sin(th);
      var b = 0.30 + Math.random() * 0.70;
      col[i * 3] = b * 0.92; col[i * 3 + 1] = b * 0.96; col[i * 3 + 2] = b;
    }
    var g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    return new THREE.Points(g, new THREE.PointsMaterial({
      size: r * 0.006, sizeAttenuation: true, map: glowTexture(), vertexColors: true,
      transparent: true, depthWrite: false, blending: THREE.AdditiveBlending
    }));
  }

  var NEB_PAL = {
    m42: ['rgba(255,150,120,', 'rgba(190,120,255,', 'rgba(120,190,255,', 'rgba(255,230,190,'],
    m1: ['rgba(255,120,80,', 'rgba(255,80,60,', 'rgba(150,190,255,', 'rgba(255,210,140,'],
    m16: ['rgba(255,170,120,', 'rgba(255,120,90,', 'rgba(120,170,255,', 'rgba(240,220,180,'],
    carina: ['rgba(255,140,90,', 'rgba(230,110,140,', 'rgba(140,200,255,', 'rgba(255,235,200,']
  };
  function nebulaTexture(kind) {
    var c = document.createElement('canvas'); c.width = c.height = 160;
    var x = c.getContext('2d');
    x.clearRect(0, 0, 160, 160);
    var cols = NEB_PAL[kind] || NEB_PAL.m42;
    for (var i = 0; i < 70; i++) {
      var a = Math.random() * 6.2832, rr = Math.pow(Math.random(), 0.6) * 62;
      var px = 80 + Math.cos(a) * rr, py = 80 + Math.sin(a) * rr * 0.72;
      var rad = 6 + Math.random() * 22;
      var g2 = x.createRadialGradient(px, py, 0, px, py, rad);
      var col = cols[Math.floor(Math.random() * cols.length)];
      g2.addColorStop(0, col + '0.55)'); g2.addColorStop(1, col + '0)');
      x.fillStyle = g2; x.beginPath(); x.arc(px, py, rad, 0, 6.2832); x.fill();
    }
    var t = new THREE.CanvasTexture(c);
    return t;
  }

  var NEB_COL = {
    m42: [0xff9a78, 0xbe78ff, 0x78beff, 0xffe6be],
    m1: [0xff7850, 0xff503c, 0x96beff, 0xffd28c],
    m16: [0xffaa78, 0xff785a, 0x78aaff, 0xf0dcb4],
    carina: [0xff8c5a, 0xe66e8c, 0x8cc8ff, 0xffebc8]
  };
  var NEB_IMG = { m42: 1, m1: 1, m16: 1, m57: 1, m8: 1, m27: 1, m78: 1 };
  function nebTexture(id) {
    if (nebTexCache[id]) return nebTexCache[id];
    var t = new THREE.TextureLoader().load('img/neb/' + id + '.jpg', function (tx) {
      var c = capImg(tx.image);
      if (c !== tx.image) { tx.image = c; tx.needsUpdate = true; }
    });
    t.minFilter = THREE.LinearFilter;
    nebTexCache[id] = t;
    return t;
  }
  function bhTexture() {
    if (bhTex) return bhTex;
    var c = document.createElement('canvas'); c.width = c.height = 256;
    var x = c.getContext('2d');
    x.clearRect(0, 0, 256, 256);
    var g = x.createRadialGradient(128, 128, 74, 128, 128, 122);
    g.addColorStop(0, 'rgba(255,255,255,0)');
    g.addColorStop(0.30, 'rgba(255,236,190,0.95)');
    g.addColorStop(0.42, 'rgba(255,176,80,0.75)');
    g.addColorStop(0.62, 'rgba(255,120,40,0.28)');
    g.addColorStop(1, 'rgba(255,90,20,0)');
    x.beginPath(); x.arc(128, 128, 122, 0, 6.2832); x.fillStyle = g; x.fill();
    x.beginPath(); x.arc(128, 128, 78, 0, 6.2832); x.fillStyle = '#000'; x.fill();
    x.beginPath(); x.arc(128, 128, 80, 0, 6.2832); x.lineWidth = 5; x.strokeStyle = 'rgba(255,240,205,0.95)'; x.stroke();
    bhTex = new THREE.CanvasTexture(c);
    return bhTex;
  }
  function nebulaCloud(kind, sizeWorld) {
    var N = 900, pos = new Float32Array(N * 3), col = new Float32Array(N * 3);
    var pal = (NEB_COL[kind] || NEB_COL.m42).map(function (h) { return new THREE.Color(h); });
    var c = new THREE.Color();
    for (var i = 0; i < N; i++) {
      var u = Math.random() * 2 - 1, th = Math.random() * 6.2832, sq = Math.sqrt(1 - u * u);
      var r = Math.pow(Math.random(), 0.55);
      pos[i * 3] = sq * Math.cos(th) * r;
      pos[i * 3 + 1] = u * r * 0.62;
      pos[i * 3 + 2] = sq * Math.sin(th) * r * 0.55;
      c.copy(pal[Math.floor(Math.random() * pal.length)]);
      var b = 0.45 + Math.random() * 0.55;
      col[i * 3] = c.r * b; col[i * 3 + 1] = c.g * b; col[i * 3 + 2] = c.b * b;
    }
    var g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    var m = new THREE.PointsMaterial({
      size: sizeWorld * 0.22, sizeAttenuation: true, map: glowTexture(), vertexColors: true,
      transparent: true, opacity: 0.85, depthWrite: false, blending: THREE.AdditiveBlending
    });
    return new THREE.Points(g, m);
  }

  function galaxyCloud(g) {
    var isEll = /إهليلج/.test(g.t);
    var N = isEll ? 2200 : 3000;
    var pos = new Float32Array(N * 3), col = new Float32Array(N * 3);
    var cCore = new THREE.Color(0xffb066);
    var cMid = new THREE.Color(0xffe4c0);
    var cEdge = new THREE.Color(0x9ec6ff);
    var ellCore = new THREE.Color(0xffc46a), ellEdge = new THREE.Color(0xff9a4a);
    for (var i = 0; i < N; i++) {
      var x, y, z, rr;
      if (isEll) {
        var u = Math.random() * 2 - 1, th = Math.random() * 6.2832, q = Math.pow(Math.random(), 0.4);
        var sq = Math.sqrt(1 - u * u);
        x = 0.55 * q * sq * Math.cos(th); z = 0.55 * q * sq * Math.sin(th); y = 0.36 * q * u;
        rr = Math.min(1, Math.sqrt(x * x + y * y + z * z) / 0.55);
      } else {
        // exponential disk radius
        var uu = Math.random();
        rr = Math.min(1, -Math.log(1 - uu * 0.985) / 3.2);
        var arm = Math.floor(Math.random() * 2);
        var ang = arm * Math.PI + rr * 6.0 + (Math.random() - 0.5) * (0.55 - rr * 0.35);
        var spread = (Math.random() - 0.5) * (0.03 + rr * 0.05);
        var rad = 0.02 + rr * 0.98;
        x = rad * Math.cos(ang) + spread * Math.cos(ang + 1.5708);
        z = rad * Math.sin(ang) + spread * Math.sin(ang + 1.5708);
        y = (Math.random() - 0.5) * Math.max(0.004, 0.05 * (1 - rr) * (1 - rr));
      }
      var c;
      if (isEll) c = ellCore.clone().lerp(ellEdge, rr);
      else c = rr < 0.35 ? cCore.clone().lerp(cMid, rr / 0.35) : cMid.clone().lerp(cEdge, (rr - 0.35) / 0.65);
      pos[i * 3] = x; pos[i * 3 + 1] = y; pos[i * 3 + 2] = z;
      col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
    }
    var geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
    var mat = new THREE.PointsMaterial({
      size: isEll ? 0.016 : 0.013, sizeAttenuation: true, map: glowTexture(),
      vertexColors: true, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending
    });
    var pts = new THREE.Points(geo, mat);
    pts.userData.flat = isEll ? 0.6 : 0.22;
    // centred soft bulge glow, exactly on the rotation centre
    var bulge = new THREE.Sprite(new THREE.SpriteMaterial({
      map: glowTexture(), color: 0xffcf8a, transparent: true, opacity: 0.75,
      depthWrite: false, blending: THREE.AdditiveBlending
    }));
    bulge.scale.set(0.34, 0.34, 1);
    bulge.userData.bulge = true;
    pts.add(bulge);
    return pts;
  }

  function buildGalaxies() {
    clearScene();
    if (glow) glow.visible = false;
    if (starSphere) starSphere.visible = false;
    scene.add(bgStars(2500, 300));
    galSprites = []; galGlows = []; focusGal = null;
    var mw = new THREE.Sprite(new THREE.SpriteMaterial({
      map: glowTexture(), color: 0x9fc4ff, transparent: true, opacity: 0.5,
      depthWrite: false, blending: THREE.AdditiveBlending
    }));
    mw.scale.set(0.1, 0.1, 1);
    mw.position.set(0, 0, 0);
    scene.add(mw);
    D.galaxies.forEach(function (g, i) {
      var mat = new THREE.SpriteMaterial({ map: glowTexture(), color: 0xffdca8, transparent: true, depthWrite: false });
      var sz = Math.max(0.02, g.size * Math.PI / 180 * g.mly * 2) * 3.5;
      var cloud = galaxyCloud(g);
      cloud.position.set(g.x, g.y, g.z);
      cloud.userData.size = sz;
      cloud.rotation.set(0.9 + Math.random() * 0.5, Math.random() * 6.28, 0.35 + Math.random() * 0.4);
      scene.add(cloud);
      galGlows.push(cloud);
      var pick = new THREE.Sprite(new THREE.SpriteMaterial({ map: glowTexture(), color: 0xffffff, transparent: true, opacity: 0.001, depthWrite: false }));
      pick.position.set(g.x, g.y, g.z);
      pick.userData = { i: i, size: sz, aspect: 1 };
      pick.scale.set(sz, sz, 1);
      scene.add(pick);
      galSprites.push(pick);
    });
    bname.textContent = 'المجرات';
    bmeta.innerHTML = '<div>' + ar(D.galaxies.length) + ' أجسام: ٨ مجرات وسديمين، على مسافاتها الحقيقية</div><div>المقياس: كل وحدة = مليون سنة ضوئية</div>';
    factsEl.innerHTML = '';
    var li = document.createElement('li');
    var p2 = document.createElement('p');
    p2.textContent = 'النقطة الزرقاء في النص هي مجرتنا درب التبانة. أندروميدا على ٢٫٤٥ مليون سنة ضوئية، ومسييه ٨٧ على ٥٣٫٥ مليون. سديم الجبار والثريا جوه مجرتنا، فبتلاقيهم لما تقرّب على النص.';
    li.appendChild(p2);
    var a2 = document.createElement('a');
    a2.textContent = 'المصدر: ' + D.galaxies_source.s;
    a2.href = D.galaxies_source.u;
    li.appendChild(a2);
    factsEl.appendChild(li);
  }

  function distText(ly) {
    if (ly >= 1e9) return arNum(ly / 1e9, 2) + ' مليار سنة ضوئية';
    if (ly >= 1e6) return arNum(ly / 1e6, 2) + ' مليون سنة ضوئية';
    return arNum(ly, 0) + ' سنة ضوئية';
  }

  var deepGroup = 'neb', deepIdx = [], deepCentroid = new THREE.Vector3(), deepSpread = 1;
  function deepGroupOf(g) {
    var t = g.t || '';
    if (t.indexOf('كوازار') >= 0) return 'qso';
    if (t.indexOf('ثقب أسود') >= 0) return 'bh';
    return 'neb';
  }
  function deepMaxMly() {
    var m = 0;
    D.deepsky.forEach(function (g) { if (deepGroupOf(g) === deepGroup && g.mly > m) m = g.mly; });
    return m || 1;
  }
  function deepFit() { return fitDistance(Math.max(deepSpread, deepMaxMly() * 0.02) * 1.55); }
  function deepCenter() {
    deepCentroid.set(0, 0, 0);
    var n = 0;
    deepIdx.forEach(function (i) { var g = D.deepsky[i]; deepCentroid.x += g.x; deepCentroid.y += g.y; deepCentroid.z += g.z; n++; });
    if (n) deepCentroid.multiplyScalar(1 / n);
    var m = 0;
    deepIdx.forEach(function (i) {
      var g = D.deepsky[i];
      var dx = g.x - deepCentroid.x, dy = g.y - deepCentroid.y, dz = g.z - deepCentroid.z;
      var d = Math.sqrt(dx * dx + dy * dy + dz * dz);
      if (d > m) m = d;
    });
    deepSpread = Math.max(m, deepMaxMly() * 0.02, 1e-9);
  }
  function buildNebStrip() {
    var row = document.getElementById('nsrow');
    if (!row) return;
    row.innerHTML = '';
    var hd = document.getElementById('nshead');
    if (hd) hd.textContent = (deepGroup === 'qso')
      ? 'الكوازارات — كل صورة حقيقية للجسم، والمسافة زمن السفر الضوئي، والمصدر تحت كل كارت. اسحب يمين وشمال.'
      : 'السدم والعناقيد — كل صورة من ناسا، والمسافة والمصدر تحت كل واحدة. اسحب يمين وشمال.';
    D.deepsky.forEach(function (g, i) {
      if (deepGroupOf(g) !== deepGroup) return;
      var card = document.createElement('div');
      card.className = 'nscard';
      var img = document.createElement('img');
      img.src = (deepGroup === 'qso' ? 'img/qso/' : 'img/neb/') + g.id + '.jpg';
      img.alt = g.n;
      img.loading = 'lazy';
      img.onerror = function () { img.style.display = 'none'; };
      card.appendChild(img);
      var b = document.createElement('div');
      b.className = 'nsbody';
      var h = document.createElement('h3');
      h.textContent = g.n;
      b.appendChild(h);
      var m = document.createElement('div');
      m.className = 'nsmeta';
      m.textContent = g.t + ' · ' + distText(g.ly) + (g.c ? ' · ' + consName(g.c) : '');
      b.appendChild(m);
      var a2 = document.createElement('a');
      a2.href = g.srcu || D.deepsky_src.u;
      a2.textContent = 'المصدر: ' + (g.src || D.deepsky_src.s);
      b.appendChild(a2);
      card.appendChild(b);
      row.appendChild(card);
    });
  }
  function applyDeepLayout() {
    if (mode !== 'deepsky') return;
    var strip = document.getElementById('nebstrip');
    var on = (deepGroup === 'neb' || deepGroup === 'qso');
    if (strip) strip.style.display = on ? 'flex' : 'none';
    document.body.classList.toggle('nebon', on);
    ['stage', 'hud', 'chips', 'modelabel'].forEach(function (id) {
      var el = document.getElementById(id);
      if (el) el.style.display = on ? 'none' : '';
    });
    var mn = document.querySelector('main');
    if (mn) mn.style.display = on ? 'none' : '';
  }
  function buildDeepSky() {
    clearScene();
    if (glow) glow.visible = false;
    if (starSphere) starSphere.visible = false;
    deepSprites = []; deepClouds = []; nebSprites = []; focusDeep = null;
    scene.add(bgStars(1400, 900));
    cmbMesh = null;
    deepIdx = [];
    D.deepsky.forEach(function (g, i) { if (deepGroupOf(g) === deepGroup) deepIdx.push(i); });
    var maxMly = deepMaxMly();
    deepCenter();
    function deepPos(g) {
      return new THREE.Vector3(g.x, g.y, g.z);
    }
    deepIdx.forEach(function (i, k) {
      var g = D.deepsky[i];
      var dp = deepPos(g);
      var glowS = new THREE.Sprite(new THREE.SpriteMaterial({
        map: glowTexture(), color: 0xffcf8a, transparent: true, opacity: 0.5,
        depthWrite: false, blending: THREE.AdditiveBlending
      }));
      glowS.position.copy(dp);
      glowS.userData = { size: Math.max(0.00002, g.size * Math.PI / 180 * g.mly * 2) * 3, aspect: 1 };
      scene.add(glowS);
      galGlows.push(glowS);
      var mat = new THREE.SpriteMaterial({ map: glowTexture(), color: 0xffe0b0, transparent: true, depthWrite: false });
      var sp = new THREE.Sprite(mat);
      sp.position.copy(dp);
      sp.userData = { i: i, size: Math.max(0.00002, g.size * Math.PI / 180 * g.mly * 2) * 3, aspect: 1 };
      scene.add(sp);
      deepSprites.push(sp);
      if (deepGroup === 'neb' && NEB_IMG[g.id]) {
        mat.opacity = 0.0;
        var nsp = new THREE.Sprite(new THREE.SpriteMaterial({
          map: nebTexture(g.id), transparent: true, depthWrite: false, opacity: 0.96
        }));
        nsp.position.copy(dp);
        nsp.userData = { nebImg: true, base: sp.userData.size * 1.15 };
        nsp.scale.set(nsp.userData.base, nsp.userData.base, 1);
        scene.add(nsp);
        nebSprites.push(nsp);
      } else if (g.id === 'm1' || g.id === 'm42' || g.id === 'm16' || g.id === 'carina') {
        mat.opacity = 0.0;
        var nc = nebulaCloud(g.id, sp.userData.size * 1.4);
        nc.position.copy(dp);
        nc.userData.neb = true;
        scene.add(nc);
        deepClouds.push(nc);
      } else if (deepGroup === 'bh') {
        mat.map = bhTexture(); mat.color.set(0xffffff); mat.opacity = 1;
        mat.blending = THREE.NormalBlending;
      } else {
        mat.color.set(0x9fd0ff);
      }
    });
    var lb = document.getElementById('labels');
    deepLabels = [];
    if (lb) {
      lb.innerHTML = '';
      deepIdx.forEach(function (i, k) {
        var g = D.deepsky[i];
        var el = document.createElement('div');
        el.className = 'dlabel';
        var ln = document.createElement('i');
        var tx = document.createElement('span');
        tx.textContent = g.n;
        el.appendChild(ln); el.appendChild(tx);
        lb.appendChild(el);
        deepLabels.push({ el: el, line: ln, k: k, i: i, w: g.n.length * 7 + 16, ang: -1.1 + k * 0.36 });
      });
    }
    var gname = deepGroup === 'bh' ? 'الثقوب السوداء' : (deepGroup === 'qso' ? 'الكوازارات' : 'السدم والعناقيد');
    bname.textContent = 'الفضاء السحيق — ' + gname;
    bmeta.innerHTML = '<div>' + ar(deepIdx.length) + ' أجسام في قسم ' + gname + '</div><div>المقياس: كل وحدة = مليون سنة ضوئية · الزوم بيبدأ على مقاس القسم</div>';
    factsEl.innerHTML = '';
    var li = document.createElement('li');
    var p2 = document.createElement('p');
    p2.textContent = 'السدم الأربعة جوه مجرتنا على بعد آلاف السنين الضوئية. القوس أ* هو الثقب الأسود في مركز مجرتنا على ٢٦٬٩٩٦ سنة ضوئية. M٨٧* في مجرة مسييه ٨٧ على ٥٣٫٥ مليون. الكوازار ٣C ٢٧٣ على ٢٫٤٤ مليار. الكرة الخفيفة حوالين كل حاجة هي حافة الكون المرئي على ٤٦٬٥٠٠ مليون سنة ضوئية. قرّب براحتك، الزوم بيشتغل على كل المقاييس.';
    li.appendChild(p2);
    var a2 = document.createElement('a');
    a2.textContent = 'المصادر: ' + D.deepsky_src.s + ' · ' + D.cmb.s;
    a2.href = D.deepsky_src.u;
    li.appendChild(a2);
    factsEl.appendChild(li);
  }

  function renderDeep(i) {
    var g = D.deepsky[i];
    bname.textContent = g.n;
    bmeta.innerHTML = '<div>' + g.t + '</div><div>البُعد: ' + distText(g.ly) + '</div>' +
      (g.c ? '<div>الكوكبة: ' + consName(g.c) + '</div>' : '');
    factsEl.innerHTML = '';
    var li = document.createElement('li');
    var p2 = document.createElement('p');
    p2.textContent = 'الموضع محسوب من إحداثياته الحقيقية × المسافة. الحجم المرسوم للعرض مش بمقياس المسافة.';
    li.appendChild(p2);
    if (g.src) {
      var ps = document.createElement('p');
      ps.textContent = 'مصدر المسافة والتصنيف: ' + g.src;
      li.appendChild(ps);
    }
    var a2 = document.createElement('a');
    a2.textContent = 'المصدر: ' + D.deepsky_src.s;
    a2.href = D.deepsky_src.u;
    li.appendChild(a2);
    factsEl.appendChild(li);
    video.href = D.channel;
    video.textContent = '▶ القناة على يوتيوب';
    if (window.lbBodyVideo) window.lbBodyVideo(null);
  }

  function travelToDeep(i) {
    focusDeep = i;
    var g = D.deepsky[i];
    var size = Math.max(0.00002, g.size * Math.PI / 180 * g.mly * 2) * 3;
    fly = { t0: performance.now(), dur: 1500, fromR: camR, toR: Math.max(0.00004, size * 2.2) };
    renderDeep(i);
    hideTravel();
  }

  function renderGalaxy(i) {
    var g = D.galaxies[i];
    bname.textContent = g.n;
    var dist = g.ly >= 1e6 ? (ar((g.ly / 1e6).toFixed(2)) + ' مليون سنة ضوئية')
      : (ar(g.ly.toLocaleString('en-US')) + ' سنة ضوئية');
    bmeta.innerHTML = '<div>' + g.t + '</div><div>البُعد: ' + dist + '</div><div>الكوكبة: ' + consName(g.c) + '</div>';
    factsEl.innerHTML = '';
    var li = document.createElement('li');
    var p2 = document.createElement('p');
    p2.textContent = 'المسافة ' + distText(g.ly) + '، والحجم مرسوم أكبر عشان تشوفها.';
    li.appendChild(p2);
    var a2 = document.createElement('a');
    a2.textContent = 'المصدر: ' + D.galaxies_source.s;
    a2.href = D.galaxies_source.u;
    li.appendChild(a2);
    factsEl.appendChild(li);
    video.href = D.channel;
    video.textContent = '▶ القناة على يوتيوب';
    if (window.lbBodyVideo) window.lbBodyVideo(null);
  }

  function travelToGalaxy(i) {
    focusGal = i;
    var g = D.galaxies[i];
    var size = Math.max(0.02, g.size * Math.PI / 180 * g.mly * 2) * 3.5;
    fly = { t0: performance.now(), dur: 1500, fromR: camR, toR: Math.max(0.0018, size * 3.6) };
    renderGalaxy(i);
    hideTravel();
  }

  function buildCosmos() {
    clearScene();
    if (glow) glow.visible = false;
    if (starSphere) starSphere.visible = true;
    sunMarker = new THREE.Mesh(new THREE.SphereGeometry(0.03, 16, 12),
      new THREE.MeshBasicMaterial({ color: 0xffd27a }));
    scene.add(sunMarker);
    var N = D.stars.length, pos = new Float32Array(N * 3);
    starPos = [];
    D.stars.forEach(function (st, i) {
      pos[i * 3] = st.x; pos[i * 3 + 1] = st.y; pos[i * 3 + 2] = st.z;
      starPos.push(new THREE.Vector3(st.x, st.y, st.z));
    });
    var g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    var sc = document.createElement('canvas'); sc.width = sc.height = 64;
    var sx = sc.getContext('2d');
    var rg = sx.createRadialGradient(32, 32, 0, 32, 32, 32);
    rg.addColorStop(0, 'rgba(255,255,255,1)');
    rg.addColorStop(0.25, 'rgba(255,246,214,0.92)');
    rg.addColorStop(0.55, 'rgba(255,226,160,0.30)');
    rg.addColorStop(1, 'rgba(255,210,120,0)');
    sx.fillStyle = rg; sx.fillRect(0, 0, 64, 64);
    var dotTex = new THREE.CanvasTexture(sc);
    starPoints = new THREE.Points(g, new THREE.PointsMaterial({
      color: 0xffffff, map: dotTex, size: 0.62, sizeAttenuation: true,
      transparent: true, depthWrite: false, blending: THREE.AdditiveBlending
    }));
    scene.add(starPoints);
    var sunSpr = new THREE.Sprite(new THREE.SpriteMaterial({
      map: dotTex, color: 0xffc65a, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending
    }));
    sunSpr.scale.set(2.2, 2.2, 1);
    sunSpr.position.set(0, 0, 0);
    scene.add(sunSpr);
    cosmoSun = sunSpr;
    focusStar = null;
    buildStarLabels();
    if (glow) glow.scale.set(0.12, 0.12, 1);
    bname.textContent = 'خريطة الكون';
    bmeta.innerHTML = '<div>' + ar(D.stars.length) + ' نجم وجسم قريب داخل ٢٠ سنة ضوئية</div><div>المسافة بالمقياس: كل وحدة = سنة ضوئية</div>';
    factsEl.innerHTML = '';
    var li0 = document.createElement('li');
    var p0 = document.createElement('p');
    p0.textContent = 'النجوم هنا مش صورة: كل واحدة في موضعها المحسوب من إحداثياتها الحقيقية (مطلع مستقيم وميل) ومسافتها. دوس على أي نجمة تشوف اسمها وبُعدها وكوكبتها. الشمس هي النقطة الدهبية في النص.';
    li0.appendChild(p0);
    var a0 = document.createElement('a');
    a0.textContent = 'المصدر: ' + D.stars_source.s;
    a0.href = D.stars_source.u;
    li0.appendChild(a0);
    var noAr = D.stars.filter(function (s) { return !(((D.starnames || {})[s.n] || [''])[0]); }).length;
    var p4 = document.createElement('p');
    p4.textContent = 'الأسماء العربية للنجوم من ويكيبيديا العربية (ar.wikipedia.org). ' + ar(noAr) + ' من ' + ar(D.stars.length) + ' نجم مفيش لهم اسم عربي تقليدي في أي مصدر، وبنكتب اسمهم العلمي زي ما هو.';
    li0.appendChild(p4);
    factsEl.appendChild(li0);
  }

  function buildStarLabels() {
    var box = document.getElementById('labels');
    if (!box) return;
    box.innerHTML = ''; starLabels = [];
    var order = D.stars.map(function (_, i) { return i; })
      .sort(function (a, b) { return D.stars[a].d - D.stars[b].d; }).slice(0, 12);
    order.forEach(function (i) {
      var el = document.createElement('div');
      el.className = 'slabel';
      el.textContent = starShort(D.stars[i]);
      box.appendChild(el);
      starLabels.push({ el: el, i: i });
    });
  }

  function updateLabels() {
    if (!starLabels.length || !starPoints) return;
    var w = stage.clientWidth, h = stage.clientHeight;
    // الأسماء كانت بتتراكب فوق بعضها في وسط الشاشة فتبقى مش مقروءة. الحل: الاسم الأقرب
    // لمركز الشاشة بيكسب، وأي اسم بيتقاطع معاه بيتشال — بدل ما نرسم ١٠٧ اسم فوق بعض.
    var cand = [];
    starLabels.forEach(function (L) {
      var v = starPos[L.i].clone().project(camera);
      if (v.z > 1) { L.el.style.display = 'none'; return; }
      var x = (v.x * 0.5 + 0.5) * w, y = (-v.y * 0.5 + 0.5) * h;
      if (x < -60 || x > w + 60 || y < -20 || y > h + 20) { L.el.style.display = 'none'; return; }
      cand.push({ L: L, x: x, y: y, d: (x - w / 2) * (x - w / 2) + (y - h / 2) * (y - h / 2) });
    });
    cand.sort(function (a, b) { return a.d - b.d; });
    var placed = [];
    cand.forEach(function (c) {
      for (var k = 0; k < placed.length; k++) {
        if (Math.abs(placed[k][0] - c.x) < 104 && Math.abs(placed[k][1] - c.y) < 30) {
          c.L.el.style.display = 'none';
          return;
        }
      }
      placed.push([c.x, c.y]);
      c.L.el.style.display = 'block';
      c.L.el.style.left = c.x + 'px'; c.L.el.style.top = c.y + 'px';
    });
  }

  function renderStar(st) {
    bname.textContent = starName(st);
    bmeta.innerHTML = '<div>البُعد: ' + ar(st.d) + ' سنة ضوئية</div>' +
      (st.c ? '<div>الكوكبة: ' + consName(st.c) + '</div>' : '') +
      (st.sp ? '<div>التصنيف الطيفي: ' + st.sp + '</div>' : '');
    factsEl.innerHTML = '';
    var li = document.createElement('li');
    var p2 = document.createElement('p');
    p2.textContent = ar('أقرب ' + D.stars.length + ' جسم معروف داخل ٢٠ سنة ضوئية، وموضعه هنا محسوب من الإحداثيات والمسافة الحقيقية.');
    li.appendChild(p2);
    if (!((D.starnames || {})[st.n] || [''])[0]) {
      var p3 = document.createElement('p');
      p3.textContent = 'النجم ده مفيش له اسم عربي متعارف عليه في أي مصدر، فالمكتوب هو تعيينه العلمي زي ما هو.';
      li.appendChild(p3);
    }
    var a2 = document.createElement('a');
    a2.textContent = 'المصدر: ' + D.stars_source.s;
    a2.href = D.stars_source.u;
    li.appendChild(a2);
    factsEl.appendChild(li);
    video.href = D.channel;
    video.textContent = '▶ القناة على يوتيوب';
    if (window.lbBodyVideo) window.lbBodyVideo(null);
  }

  function travelToStar(i) {
    var st = D.stars[i];
    focusStar = i;
    fly = { t0: performance.now(), dur: 1500, fromR: camR, toR: 0.9 };
    renderStar(st);
    hideTravel();
  }

  function posOf(b, days) {
    var R = dispDist(b.a);
    var ang = (Math.PI * 2) * (days / b.period) + (b._m0 || 0);
    return new THREE.Vector3(Math.cos(ang) * R, 0, Math.sin(ang) * R);
  }

  function layout() {
    BODIES.forEach(function (b) {
      var pv = pivots[b.id];
      if (!pv) return;
      if (b.id === 'sun') { pv.position.set(0, 0, 0); return; }
      if (b.parent && byId[b.parent]) {
        var pp = posOf(byId[b.parent], simDays);
        var mang = (Math.PI * 2) * (simDays / b.period);
        var md = satDist(b);
        pv.position.set(pp.x + Math.cos(mang) * md, 0, pp.z + Math.sin(mang) * md);
      } else {
        pv.position.copy(posOf(b, simDays));
      }
      var mesh = pv.children[0];
      if (mesh && b.rot_h) mesh.rotation.y = (Math.PI * 2) * (simDays * 24 / b.rot_h) + (b._spin || 0);
    });
    if (saturnRing && pivots.saturn) {
      saturnRing.position.set(0, 0, 0);
      var sp = pivots.saturn.position;
      var sh = ringMats[0];
      if (sh) sh.rotation.z = Math.atan2(sp.z, -sp.x);
    }
  }

  function screenSizeFix() {
    if (mode !== 'simple' && mode !== 'real') return;
    var hh = stage.clientHeight || 1;
    var tanH = Math.tan(camera.fov * Math.PI / 360);
    BODIES.forEach(function (b) {
      var m = meshOf(b.id);
      if (!m) return;
      var r = bodyRadius(b);
      var d = Math.max(0.0001, camera.position.distanceTo(worldPos(b.id)));
      var px = (r / d) * (hh / 2) / tanH;
      var minPx = b.id === 'sun' ? 3.4 : 2.2;
      var maxPx = b.id === focusId ? 1e9 : 26;
      var f = 1;
      if (px > 0 && px < minPx) f = minPx / px;
      else if (px > maxPx) f = maxPx / px;
      m.scale.setScalar(f);
      var pv = pivots[b.id];
      if (pv) for (var i = 0; i < pv.children.length; i++) {
        var c = pv.children[i];
        if (c.userData && c.userData.bodyGlow) c.scale.set(r * 2.1 * f, r * 2.1 * f, 1);
      }
    });
  }

  function moonSepFix() {
    if (!camera) return;
    var camDir = new THREE.Vector3();
    camera.getWorldDirection(camDir);
    var v = new THREE.Vector3();
    for (var i = 0; i < BODIES.length; i++) {
      var b = BODIES[i];
      if (!b.parent) continue;
      var pv = pivots[b.id], pp = pivots[b.parent];
      if (!pv || !pp) continue;
      var pm = meshOf(b.parent), sm = meshOf(b.id);
      var rpW = bodyRadius(byId[b.parent]) * (pm ? pm.scale.x : 1);
      var rsW = bodyRadius(b) * (sm ? sm.scale.x : 1);
      var need = rpW * 1.20 + rsW;
      var md = satDist(b);
      var base = Math.atan2(pv.position.z - pp.position.z, pv.position.x - pp.position.x);
      var ok = null;
      for (var k = 0; k <= 24 && ok === null; k++) {
        var cand = [base, base + k * 0.035, base - k * 0.035];
        for (var c = 0; c < cand.length; c++) {
          v.set(Math.cos(cand[c]) * md, 0, Math.sin(cand[c]) * md);
          var along = v.dot(camDir);
          var perp = Math.sqrt(Math.max(0, v.lengthSq() - along * along));
          if (perp >= need) { ok = cand[c]; break; }
        }
      }
      if (ok === null) { ok = base; md = md * 1.8; }
      pv.position.set(pp.position.x + Math.cos(ok) * md, pp.position.y, pp.position.z + Math.sin(ok) * md);
    }
  }

  function meshOf(id) {
    for (var i = 0; i < meshes.length; i++) if (meshes[i].userData.id === id) return meshes[i];
    return null;
  }

  function worldPos(id) {
    var pv = pivots[id];
    return pv ? pv.position.clone() : new THREE.Vector3();
  }

  function updateLOD() {
    if (texBroken) return;
    for (var i = 0; i < BODIES.length; i++) {
      var b = BODIES[i];
      if (!HIRES[b.id]) continue;
      var m = meshOf(b.id);
      if (!m || !m.material) continue;
      var near = camera.position.distanceTo(worldPos(b.id)) < dispRadius(b.radius_km) * 9;
      if (near && m.userData.lod !== 'hi') {
        m.userData.lod = 'hi';
        if (hiTex[b.id]) {
          m.material.map = hiTex[b.id];
          if (BUMP[b.id] && matReliefOK(m.material)) m.material.bumpMap = hiTex[b.id];
          if (normTex[b.id] && matReliefOK(m.material)) { m.material.normalMap = normTex[b.id]; m.material.normalScale = new THREE.Vector2(0.85, 0.85); }
          m.material.needsUpdate = true;
        }
        else if (!hiLoading[b.id]) {
          hiLoading[b.id] = true;
          (function (id) {
            loadTex(HIRES[id], function (t) {
              hiTex[id] = t;
              var mm = meshOf(id);
              if (mm && mm.userData.lod === 'hi') {
                mm.material.map = t;
                if (BUMP[id] && matReliefOK(mm.material)) mm.material.bumpMap = t;
                if (normTex[id] && matReliefOK(mm.material)) { mm.material.normalMap = normTex[id]; mm.material.normalScale = new THREE.Vector2(0.85, 0.85); }
                mm.material.needsUpdate = true;
              }
            });
          })(b.id);
        }
      if (near && NORMS[b.id] && !normTex[b.id] && !normLoading[b.id]) {
        normLoading[b.id] = true;
        (function (id) {
          loadTex(NORMS[id], function (t) {
            normTex[id] = t;
            var mm = meshOf(id);
            if (mm && mm.material && mm.userData.lod === 'hi' && matReliefOK(mm.material)) {
              mm.material.normalMap = t;
              mm.material.normalScale = new THREE.Vector2(0.85, 0.85);
              mm.material.needsUpdate = true;
            }
          });
        })(b.id);
      }
      } else if (!near && m.userData.lod === 'hi' && m.userData.loTex) {
        m.userData.lod = 'lo';
        m.material.map = m.userData.loTex;
        m.material.needsUpdate = true;
      }
    }
  }

  // بصمة البناء: build.sh بيكتب assets/build.js قبل كل بناء، وبتظهر في سطر المقياس
  function paintBuildStamp() {
    if (!window.__lbBuild) return;
    var ap = document.getElementById('approx');
    // بصمة البناء للمطوّر بس: في النسخة اللي بتوصل للناس السطر يفضل نضيف من غير hash
    if (ap) ap.textContent = 'عرض تقريبي: المسافات والأحجام مكبّرة.' +
      (window.__lbDebug ? ' بناء ' + window.__lbBuild + '.' : '');
  }

  // متوسط سطوع البكسل حوالين كل جسم — الرقم من ٢٥٥، مش بالعين
  // قياس الأجسام من بكسلاتها الفعلية: متوسط السطوع، والقطر بالبكسل من حدود القرص،
  // وللأرض نسبة البكسلات القريبة من أزرق المحيط (30,59,117) ±30 — دي اللي تقول إن اللي على الشاشة أرض مش كورة مضيّة.
  // ملاحظة: findMesh مكانش متعرّف في الملف أصلًا، فكل استدعاء له كان بيرمي استثناء في صمت.
  function bodyMesh(id) {
    for (var i = 0; i < meshes.length; i++) if (meshes[i].userData && meshes[i].userData.id === id) return meshes[i];
    return null;
  }

  // إحصاء صندوق واحد حوالين نقطة: متوسط السطوع، أعلى بكسل، القطر، ونسبة أزرق المحيط.
  // cy محسوب من تحت زي readPixels — الغلط القديم (H - cy) كان بيقلب الصندوق رأسيًا.
  function boxStats(cx, cy) {
    var gl = renderer.getContext();
    var W = renderer.domElement.width, H = renderer.domElement.height;
    var half = 60;
    var x0 = Math.max(0, Math.min(W - 2, cx - half));
    var y0 = Math.max(0, Math.min(H - 2, cy - half));
    var bw = Math.max(2, Math.min(half * 2, W - x0)), bh = Math.max(2, Math.min(half * 2, H - y0));
    var buf = new Uint8Array(bw * bh * 4);
    gl.readPixels(x0, y0, bw, bh, gl.RGBA, gl.UNSIGNED_BYTE, buf);
    var sum = 0, n = 0, minX = 1e9, maxX = -1e9, minY = 1e9, maxY = -1e9, blue = 0, peak = 0;
    for (var yy = 0; yy < bh; yy++) {
      for (var xx = 0; xx < bw; xx++) {
        var j = (yy * bw + xx) * 4;
        var r = buf[j], g = buf[j + 1], b = buf[j + 2];
        var v = (r + g + b) / 3;
        sum += v; n++;
        if (v > peak) peak = v;
        if (v > 30) {
          if (xx < minX) minX = xx; if (xx > maxX) maxX = xx;
          if (yy < minY) minY = yy; if (yy > maxY) maxY = yy;
        }
        if (Math.abs(r - 30) <= 30 && Math.abs(g - 59) <= 30 && Math.abs(b - 117) <= 30) blue++;
      }
    }
    return { avg: Math.round(sum / n), peak: Math.round(peak),
      dia: (maxX >= minX) ? Math.round((maxX - minX + 1 + maxY - minY + 1) / 2) : 0,
      blue: Math.round(100 * blue / n), n: n };
  }

  function projectBody(id) {
    var m = bodyMesh(id);
    if (!m) return null;
    var W = renderer.domElement.width, H = renderer.domElement.height;
    var p = m.getWorldPosition(new THREE.Vector3()).project(camera);
    return { x: Math.round((p.x * 0.5 + 0.5) * W), y: Math.round((p.y * 0.5 + 0.5) * H), W: W, H: H, z: p.z };
  }

  function measureBodies(tag) {
    try {
      var out = [];
      var ids = ['mercury', 'venus', 'earth', 'mars', 'jupiter'];
      for (var k = 0; k < ids.length; k++) {
        var pr = projectBody(ids[k]);
        if (!pr) { out.push(ids[k] + '=nomesh'); continue; }
        if (pr.z > 1 || pr.x < 0 || pr.y < 0 || pr.x >= pr.W || pr.y >= pr.H) { out.push(ids[k] + '=offscreen'); continue; }
        var st = boxStats(pr.x, pr.y);
        out.push(ids[k] + '=' + st.avg + '@' + pr.x + ',' + pr.y + ' d=' + st.dia +
                 (ids[k] === 'earth' ? ' blue=' + st.blue + '%' : ''));
      }
      // تحكّم ١: الشمس — جسم إحنا شايفينه ساطع بعيننا. لو رقمه واطي، الصندوق غلط.
      var ps = projectBody('sun');
      if (ps && ps.x >= 0 && ps.y >= 0 && ps.x < ps.W && ps.y < ps.H) {
        var ss = boxStats(ps.x, ps.y);
        out.push('sun=' + ss.avg + ' peak=' + ss.peak + ' d=' + ss.dia);
      }
      // تحكّم ٢: ركن الكانفس (فراغ) — لازم يقرب من صفر.
      var es = boxStats(8, 8);
      out.push('empty=' + es.avg + ' peak=' + es.peak);
      console.log('LBCON MEAS' + (tag ? '-' + tag : '') + ' ' + out.join(' ') +
                  ' canvas=' + renderer.domElement.width + 'x' + renderer.domElement.height);
    } catch (e) { __lbErr('measure', e); console.log('LBCON MEAS error ' + e); }
  }

  // اختبار صبر: نبعّد الكاميرا جدًا ونقرّبها جدًا ونحط الأجسام برة الكادر، ونقيس كل مرة.
  // لو أي مسار فيه استثناء (زي اللي قفل القياس قبل كده) هيبان في اللوج بدل ما يقفل التطبيق على المستخدم.
  function stressMeasure() {
    var save = camera.position.clone();
    var tgt = target.clone();
    try {
      var passes = [['OUT', 6.5], ['IN', 0.12]];
      for (var i = 0; i < passes.length; i++) {
        camera.position.copy(save.clone().sub(tgt).multiplyScalar(passes[i][1]).add(tgt));
        camera.updateMatrixWorld(true);
        if (!perfNoRender) renderer.render(scene, camera);
        measureBodies('S' + passes[i][0]);
        camera.position.copy(tgt).add(new THREE.Vector3(0.001, 0.001, 0.001));
        camera.updateMatrixWorld(true);
        if (!perfNoRender) renderer.render(scene, camera);
        measureBodies('EDGE');
      }
      console.log('LBCON STRESS ok');
    } catch (e) { __lbErr('c11', e);
      console.log('LBCON STRESS FAIL ' + e);
    } finally {
      camera.position.copy(save);
      camera.updateMatrixWorld(true);
      if (!perfNoRender) renderer.render(scene, camera);
    }
  }

  // تشخيص حاسم: نرسم الأرض بنفس التكستشر بس بمادة MeshBasicMaterial (بدون إضاءة خالص).
  // لو ظهرت ملوّنة، التكستشر والمكان سليمين والمشكلة في الشادر. لو فضلت غامقة، المشكلة في التكستشر.
  function basicProbe() {
    try {
      var m = bodyMesh('earth');
      if (!m) { console.log('LBCON BASIC nomesh'); return; }
      var mat = m.material;
      var tex = mat && mat.uniforms && mat.uniforms.uMap ? mat.uniforms.uMap.value : null;
      console.log('LBCON BASIC before type=' + (mat && mat.type) +
        ' uHas=' + (mat && mat.uniforms && mat.uniforms.uHas ? mat.uniforms.uHas.value : '-') +
        ' uAmb=' + (mat && mat.uniforms && mat.uniforms.uAmb ? mat.uniforms.uAmb.value : '-') +
        ' img=' + (tex && tex.image ? (tex.image.width + 'x' + tex.image.height) : 'none'));
      m.material = new THREE.MeshBasicMaterial({ map: tex || null, color: 0xffffff });
      m.material.needsUpdate = true;
      if (!perfNoRender) renderer.render(scene, camera);
      measureBodies('BASIC');
      m.material = mat;
      if (!perfNoRender) renderer.render(scene, camera);
      measureBodies('RESTORED');
    } catch (e) { __lbErr('c12', e); console.log('LBCON BASIC FAIL ' + e); }
  }

  function resize() {
    if (!renderer) return;
    paintBuildStamp();
    var w = stage.clientWidth, h = stage.clientHeight;
    if (!w || !h) return;
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    if (!userZoomed && !fly && focusId === 'sun') {
      if (mode === 'simple' || mode === 'real') { camRTarget = solarFit(); camR = camRTarget; }
      else if (mode === 'deepsky') { camRTarget = deepFit(); camR = camRTarget; target.copy(deepCentroid); }
      else if (mode === 'galaxies') { camRTarget = fitDistance(58); camR = camRTarget; }
    }
  }

  // أي لمسة أو تمرير = محتاجين نرندر تاني
  ['pointerdown', 'pointermove', 'wheel', 'touchstart', 'touchmove', 'keydown'].forEach(function (ev) {
    window.addEventListener(ev, function () { window.__lbDirty = true; window.__lbLastInput = performance.now(); }, { passive: true });
  });
  window.__lbDirty = true;

  // مسارات للتصوير: نفس أزرار المستخدم بالظبط، بتتنده برمجيًا عشان الـCI يقدر يصوّرها
  function shootHash() {
    var h = (location.hash || '').replace('#', '');
    if (!h) return;
    setTimeout(function () {
      try {
        if (h === 'ach') { var a = document.getElementById('achbtn'); if (a) a.click(); console.log('LBCON SHOOT ach'); }
        else if (h === 'apps') { var b = document.getElementById('appsbtn'); if (b) b.click(); console.log('LBCON SHOOT apps'); }
        else if (h === 'zoom') {
          // نفس اللي بيحصل لما المستخدم يدوس على الكوكب: الكاميرا تطير ليه
          var chip = null;
          var cs = document.querySelectorAll('#chips button, #chips .chip');
          for (var i = 0; i < cs.length; i++) if ((cs[i].textContent || '').indexOf('الأرض') >= 0) { chip = cs[i]; break; }
          if (chip) chip.click();
          console.log('LBCON SHOOT zoom chip=' + !!chip);
        }
      } catch (e) { __lbErr('shoot', e); }
    }, 4000);
  }

  // عدّاد فريمات على الشاشة في وضع التشخيص بس (#perf)
  var fpsEl = null;
  function fpsPaint(v) {
    if (location.hash.indexOf('perf') < 0) return;
    if (!fpsEl) {
      fpsEl = document.createElement('div');
      fpsEl.style.cssText = 'position:fixed;left:10px;bottom:10px;z-index:99;color:#8ff0b0;' +
        'font:700 26px/1.2 system-ui,sans-serif;background:rgba(0,0,0,.55);padding:6px 10px;border-radius:8px;direction:ltr';
      document.body.appendChild(fpsEl);
    }
    fpsEl.textContent = v + ' fps';
  }

  var bootDone = false;
  function tick() {
    requestAnimationFrame(tick);
    // الخريطة طبقة معتمة فوق المشهد: ونحن عليها الرسم ثلاثي الأبعاد شغل مهدور (بطارية وحرارة).
    // بنوقف الجسم بس ونسيب سلسلة الـrAF شغالة، فأول ما نقفل الخريطة المشهد يرجع زي ما هو.
    if (window.__lbMapOpen) return;
    var _tickStart = performance.now();
    if (window.__lastTick) { window.__profGap = (window.__profGap || 0) + (_tickStart - window.__lastTick); }
    window.__lastTick = _tickStart;
    if (!renderer) return;
    if (playing && speed !== 0) simDays += (1 / 60) * speed;
    layout();
    screenSizeFix();
    moonSepFix();
    if (glow) {
      var hh0 = stage.clientHeight || 1;
      var tanH0 = Math.tan(camera.fov * Math.PI / 360);
      var sunPv = pivots['sun'];
      var dSun = sunPv ? Math.max(0.0001, camera.position.distanceTo(sunPv.position)) : 1e9;
      var sunPx = (bodyRadius(byId['sun']) / dSun) * (hh0 / 2) / tanH0;
      var gBase = sunPx > 42 ? 0.10 : 0.55;
      glow.material.opacity = gBase + (sunPx > 42 ? 0.02 : 0.07) * Math.sin(performance.now() / 1400);
      // the corona sprites are tens of sun radii wide: fade them out as the camera closes in, otherwise a close-up is a white wash
      var ck = glow.userData.coronaKids;
      if (ck) {
        var cf = Math.max(0, Math.min(1, 1 - (sunPx - 40) / 260));
        for (var ci = 0; ci < ck.length; ci++) {
          var bo = ck[ci].userData.baseOp, fl = ck[ci].userData.floorOp || 0;
          ck[ci].material.opacity = bo * Math.max(cf, fl);   // inner halo keeps a floor so a close-up still has a limb glow
        }
      }
    }
    var focOn = !!(focusId && focusId !== 'sun');
    for (var oi = 0; oi < orbitLines.length; oi++) orbitLines[oi].visible = !focOn;

    var tgt = new THREE.Vector3(0, 0, 0);
    if (mode === 'cosmos') {
      if (focusStar !== null && starPos[focusStar]) tgt.copy(starPos[focusStar]);
    } else if (mode === 'deepsky') {
      if (focusDeep !== null && deepSprites[focusDeep]) tgt.copy(deepSprites[focusDeep].position);
      else tgt.copy(deepCentroid);
    } else if (mode === 'galaxies') {
      if (focusGal !== null && galSprites[focusGal]) tgt.copy(galSprites[focusGal].position);
    } else if (focusId !== 'sun') tgt.copy(worldPos(focusId));
    if (fly) {
      var p = Math.min(1, (performance.now() - fly.t0) / fly.dur);
      var e = p < 0.5 ? 2 * p * p : 1 - Math.pow(-2 * p + 2, 2) / 2;
      camR = fly.fromR + (fly.toR - fly.fromR) * e;
      target.lerp(tgt, 0.12 + 0.5 * e);
      if (p >= 1) { fly = null; camRTarget = camR; target.copy(tgt); }
    } else {
      camR += (camRTarget - camR) * 0.08;
      if (orbitOuter) {
        var _inFit = fitDistance(dispDist(1.52) * 1.08);
        orbitOuter.visible = !focOn && camR > _inFit * 1.5;
      }
      if (farHintEl) {
        var _inner = fitDistance(dispDist(1.52) * 1.08);
        farHintEl.style.display = ((mode === 'simple' || mode === 'real') && camR > _inner * 1.7) ? 'block' : 'none';
      }
      target.lerp(tgt, 0.08);
    }

    camera.position.set(
      target.x + camR * Math.sin(phi) * Math.sin(theta),
      target.y + camR * Math.cos(phi),
      target.z + camR * Math.sin(phi) * Math.cos(theta)
    );
    // ميل بسيط لتحت عشان الأرض (اللي على الناحية القريبة من الكاميرا) تطلع في وسط الكادر
    // بدل ما تبقى على الحرف. مش تغيير في مركز المشهد ولا في المقاسات.
    if (pitchBias) camera.position.y += pitchBias * camR;
    camera.lookAt(target);
    if (sunMat) sunMat.uniforms.uTime.value = performance.now() / 1000;
    if (sunDisc) {
      var sPivot = pivots['sun'], sRad = dispRadius(byId.sun.radius_km);
      if (sPivot) {
        var toCam = new THREE.Vector3().subVectors(camera.position, sPivot.position).normalize();
        var dCam = Math.max(sRad * 1.05, camera.position.distanceTo(sPivot.position));
        var off = sRad * 1.02;   // just outside the sphere's surface, otherwise the sphere hides the plane
        sunDisc.position.copy(sPivot.position).addScaledVector(toCam, off);
        sunDisc.quaternion.copy(camera.quaternion);
        var dw = 2.024 * (dCam - off) * sRad / Math.sqrt(Math.max(dCam * dCam - sRad * sRad, 1e-12));
        // 1.2% wider than the exact silhouette so the sphere's polygon edge can never peek out as a bright rim
        sunDisc.scale.set(dw, dw, 1);
      }
    }
    // وضع السطح المولّد اتشال خالص: مفيش شيدر بيقلّد سطح. السطح بيرجع لما يبقى فيه صور حقيقية.
    camera.near = Math.max(0.0008, camR * 0.0012);
    camera.far = Math.max(900, camR * 12);
    if (mode === 'cosmos') {
      if (starPoints) starPoints.material.size = Math.max(0.05, camR * 0.03);
      if (cosmoSun) { var ss = Math.max(0.12, camR * 0.16); cosmoSun.scale.set(ss, ss, 1); }
    }
    if (mode === 'deepsky') {
      if (starSphere) starSphere.visible = false;
      if (glow) glow.visible = false;
      var halfT = Math.tan(camera.fov * Math.PI / 360), sh = Math.max(320, stage.clientHeight);
      deepSprites.forEach(function (sp) {
        var dd = Math.max(0.01, camera.position.distanceTo(sp.position));
        var mw = 2 * halfT * dd * (80 / sh);
        var sz = Math.max(sp.userData.size, camR * 0.02, mw);
        sp.scale.set(sz, sz * (sp.userData.aspect || 1), 1);
      });
      deepClouds.forEach(function (nc) {
        var nd = Math.max(0.01, camera.position.distanceTo(nc.position));
        var nw = Math.max(nc.userData.baseW || 0, 2 * halfT * nd * (95 / sh));
        nc.userData.baseW = nw;
        nc.scale.setScalar(nw);
        nc.material.size = nw * 0.09;
      });
      nebSprites.forEach(function (s) {
        var im = s.material.map && s.material.map.image;
        var asp = (im && im.width) ? (im.width / im.height) : 1;
        var nd2 = Math.max(0.01, camera.position.distanceTo(s.position));
        var minW2 = 2 * halfT * nd2 * (95 / sh);
        var w2 = Math.max(s.userData.base, minW2);
        s.scale.set(w2, w2 / asp, 1);
      });
      if (deepLabels.length) {
        var lw = stage.clientWidth;
        var cand = [];
        deepLabels.forEach(function (L) {
          var sp = deepSprites[L.k];
          if (!sp) { L.el.style.display = 'none'; return; }
          var ps = sp.position;
          var v = ps.clone().project(camera);
          if (v.z > 1) { L.el.style.display = 'none'; return; }
          var x = (v.x * 0.5 + 0.5) * lw, y = (-v.y * 0.5 + 0.5) * sh;
          if (x < -20 || x > lw + 20 || y < -20 || y > sh + 20) { L.el.style.display = 'none'; return; }
          var side = (L.k % 2) ? 1 : -1;
          var lx = x + side * (96 + (L.k % 3) * 14);
          var ly = y + (L.k - 3) * 26;
          cand.push({ L: L, x: x, y: y, lx: lx, ly: ly, d: camera.position.distanceTo(ps) });
        });
        cand.sort(function (p, q) { return p.d - q.d; });
        var placed = [];
        cand.forEach(function (c) {
          var L = c.L, bw = L.w || 120, bh = 20;
          var hit = placed.some(function (p) {
            return Math.abs(p.x - c.lx) < (p.w + bw) / 2 + 6 && Math.abs(p.y - c.ly) < (p.h + bh) / 2 + 4;
          });
          if (hit || placed.length >= 4) { L.el.style.display = 'none'; return; }
          placed.push({ x: c.lx, y: c.ly, w: bw, h: bh });
          var dx = c.lx - c.x, dy = c.ly - c.y, len = Math.sqrt(dx * dx + dy * dy);
          L.el.style.display = 'block';
          L.el.style.left = c.lx + 'px'; L.el.style.top = c.ly + 'px';
          L.line.style.width = len + 'px';
          L.line.style.transform = 'rotate(' + Math.atan2(dy, dx) + 'rad)';
          L.line.style.left = (-dx) + 'px';
          L.line.style.top = (-dy) + 'px';
        });
      }
      galGlows.forEach(function (gl) {
        var gd = Math.max(0.01, camera.position.distanceTo(gl.position));
        var gw = Math.max(gl.userData.size, 2 * halfT * gd * (80 / sh));
        gl.scale.set(gw, gw, 1);
      });
    }
    var halfTan = Math.tan(camera.fov * Math.PI / 360);
    var scrH = Math.max(320, stage.clientHeight);
    window.__halfTan = halfTan; window.__scrH = scrH;
    if (sbEl) {
      if (mode === 'simple' || mode === 'real') {
        var auW = dispDist(1) * scrH / (2 * halfTan * Math.max(0.001, camR));
        if (auW >= 12 && auW <= 240) {
          sbEl.style.display = 'flex';
          sbEl.firstChild.style.width = Math.round(auW) + 'px';
        } else sbEl.style.display = 'none';
      } else if (mode === 'deepsky') {
        var u = Math.max(1e-9, camR * 0.15);
        var rightV = new THREE.Vector3(1, 0, 0).applyQuaternion(camera.quaternion).multiplyScalar(u);
        var pa = new THREE.Vector3(0, 0, 0).project(camera);
        var pb = rightV.project(camera);
        var pxPerU = Math.abs(pb.x - pa.x) * 0.5 * stage.clientWidth;
        var pxPerMly = pxPerU / u;
        var wantLy = (90 / pxPerMly) * 1e6;
        var p10 = Math.pow(10, Math.floor(Math.log(Math.max(1, wantLy)) / Math.LN10));
        var mm = wantLy / p10;
        var nice = (mm >= 5 ? 5 : (mm >= 2 ? 2 : 1)) * p10;
        var px = (nice / 1e6) * pxPerMly;
        if (px >= 20 && px <= 240) {
          sbEl.style.display = 'flex';
          sbEl.firstChild.style.width = Math.round(px) + 'px';
          sbEl.lastChild.textContent = distText(nice);
        } else sbEl.style.display = 'none';
      } else sbEl.style.display = 'none';
    }
    if (mode === 'galaxies') {
      galSprites.forEach(function (sp) {
        var dd = Math.max(0.01, camera.position.distanceTo(sp.position));
        var minW = 2 * halfTan * dd * (95 / scrH);
        var sz = Math.max(sp.userData.size, camR * 0.02, minW);
        sp.scale.set(sz, sz, 1);
      });
      galGlows.forEach(function (cl) {
        var dg = Math.max(0.01, camera.position.distanceTo(cl.position));
        var mw = 2 * halfTan * dg * (95 / scrH);
        var sz = Math.max(cl.userData.size, camR * 0.02, mw);
        cl.scale.set(sz, sz * (cl.userData.flat || 0.22), sz);
        var far = cl.position.length() > 220;
        var want = far ? 500 : 3000;
        if (cl.geometry.drawRange.count !== want) cl.geometry.setDrawRange(0, want);
      });
    }
    camera.updateProjectionMatrix();

    if (glow) {
      var sunD = dispRadius(byId.sun.radius_km);
      glow.material.opacity = 0.6 * Math.max(0, Math.min(1, (camR - sunD * 1.6) / (sunD * 5)));
    }
    if (starSphere) {
      var tw = 0.72 + 0.28 * (0.5 + 0.5 * Math.sin(performance.now() / 5200));
      starSphere.material.color.setScalar(0.30 * tw);
    }
    lodFrame++;
    if (lodFrame % 12 === 0) updateLOD();
    for (var mi = 0; mi < meshes.length; mi++) {
      var mm = meshes[mi];
      var dcam = mm.parent.position.distanceTo(camera.position);
      var lo = camR * 0.10, hi = camR * 0.35;
      var op = dcam <= lo ? 0 : (dcam >= hi ? 1 : (dcam - lo) / (hi - lo));
      mm.material.opacity = op;
      // جسم بيطلع أقل من ٢ بكسل على الشاشة مش بيترسم: مش هيتشاف، وبياكل draw call
      var _p = mm.geometry.parameters.radius || 0.05;
      var _px = _p * scrH / (2 * halfTan * Math.max(0.0001, dcam));
      mm.visible = op > 0.02 && _px >= 2;
      // الجسم والمدار بيظهروا ويختفوا مع بعض: في العرض الداخلي مفيش كواكب معلّقة برة المدارات
      if (mm.visible && orbitOuter && !orbitOuter.visible && !focOn) {
        var _bb = byId[mm.userData.id];
        if (_bb && _bb.a > 1.6 && !_bb.parent) mm.visible = false;
      }
    }
    if (mode === 'simple' || mode === 'real') {
      for (var pi = 0; pi < meshes.length; pi++) {
        var pm = meshes[pi];
        if (!pm.parent) continue;
        var pd = Math.max(0.0001, camera.position.distanceTo(pm.parent.position));
        var pr = pm.geometry.parameters.radius || 0.05;
        var pxs = pr * scrH / (2 * halfTan * pd);
        // أرضية الحجم على الشاشة: الكوكب لازم يبان قرص مش نقطة (٣٦ بكسل قطر تقريبًا)
        var _floor = (pm.parent && pm.parent === pivots.sun) ? 26 : (byId[pm.userData.id] && byId[pm.userData.id].parent ? 14 : 22);
        var kk = pxs < _floor ? Math.min(14, _floor / Math.max(0.0001, pxs)) : 1;
        pm.scale.setScalar(kk);
        if (pm.parent.children[1]) pm.parent.children[1].scale.set(pr * 3.4 * kk, pr * 3.4 * kk, 1);
      }
    }
    var _p0 = performance.now();
    updateHUD();
    var _p1 = performance.now();
    // بنرندر بس لما فيه حاجة بتتغيّر. تطبيق ساكن مش المفروض يحرق بطارية.
    var _moving = window.__lbBench || !!fly || (typeof speed !== 'undefined' && speed !== 0) ||
                  window.__lbDirty || (performance.now() - (window.__lbLastInput || 0) < 450);
    if (_moving) { window.__lbDirty = false; if (!perfNoRender) renderer.render(scene, camera); }
    var _p2 = performance.now();
    if (window.__prof) {
      window.__prof.hud += (_p1 - _p0);
      window.__prof.draw += (_p2 - _p1);
      window.__profN++;
      window.__profTotal = (window.__profTotal || 0) + (performance.now() - _tickStart);
      if (window.__profN % 20 === 0) {
        console.log('LBCON PROF n=' + window.__profN +
          ' tick_ms=' + Math.round(window.__profTotal) +
          ' gap_ms=' + Math.round(window.__profGap || 0) +
          ' hud=' + Math.round(window.__prof.hud) +
          ' draw=' + Math.round(window.__prof.draw) +
          ' unmeasured=' + Math.round(window.__profTotal - window.__prof.hud - window.__prof.draw));
        if (window.__profN >= 60) window.__prof = null;
      }
    }
    if (window.__wantMeasure && !window.__measured) { window.__measured = 1; measureBodies(); }
    if (window.__wantStress && !window.__stressed) { window.__stressed = 1; stressMeasure(); basicProbe(); }
    perfTick();
    if (!window.__dbgEarth && performance.now() > 8000 && LB_MODE === 'perf') {
      window.__dbgEarth = 1;
      var _e = findMesh('earth');
      if (_e) {
        _e.material = new THREE.MeshBasicMaterial({ color: 0xff0000 });
        _e.material.needsUpdate = true;
        console.log('LBCON DBG earth mesh=' + (_e.parent && _e.parent.parent === scene ? 'inScene' : 'NOTinScene') +
          ' geoR=' + _e.geometry.parameters.radius.toFixed(3) + ' scale=' + _e.scale.x.toFixed(2) +
          ' camR=' + camR.toFixed(2) + ' near=' + camera.near.toFixed(4) + ' far=' + camera.far.toFixed(1) +
          ' sceneKids=' + scene.children.length + ' calls=' + renderer.info.render.calls +
          ' tris=' + renderer.info.render.triangles + ' rendererSize=' + renderer.domElement.width + 'x' + renderer.domElement.height +
          ' stageH=' + (window.__scrH || 0) + ' build=' + (window.__lbBuild || '?') + ' dpr=' + (window.devicePixelRatio||1).toFixed(2));
      } else { console.log('LBCON DBG earth mesh not found'); }
    }
    if (LB_MODE === 'perf' && performance.now() - (window.__camT || 0) > 5000) {
      window.__camT = performance.now();
      var _vis = [];
      for (var _i = 0; _i < meshes.length; _i++) {
        var _m = meshes[_i], _p = _m.getWorldPosition(new THREE.Vector3()).project(camera);
        var _dc = _m.parent ? _m.parent.position.distanceTo(camera.position) : 0;
        var _pr = (_m.geometry.parameters.radius || 0.05) * (_m.scale ? _m.scale.x : 1);
        var _px = _pr * (window.__scrH || 800) / (2 * (window.__halfTan || 0.33) * Math.max(0.0001, _dc));
        var _scr = _m.userData.id + '@' + Math.round((_p.x * 0.5 + 0.5) * innerWidth) + ',' + Math.round((-_p.y * 0.5 + 0.5) * (window.__scrH || 800))
          + ' vis=' + (_m.visible ? 1 : 0) + ' op=' + (_m.material.opacity != null ? _m.material.opacity.toFixed(2) : '-')
          + ' sc=' + (_m.scale ? _m.scale.x.toFixed(2) : '-') + ' px=' + Math.round(_px) + ' map=' + (_m.material.map ? 1 : 0);
        _vis.push(_scr);
      }
      console.log('LBCON CAM camR=' + camR.toFixed(2) + ' mode=' + mode + ' comp=' + compressed + ' fit=' + solarFit().toFixed(2) + ' | ' + _vis.join(' '));
    }
    // قياس الـFPS مرة واحدة في العرض الافتراضي: عدد الفريمات في ٣ ثواني
    // تفصيل تكلفة الفريم: الهود، التسميات، والرسم — عشان نعرف الـ١ فريم/ثانية جاي منين
    if (!window.__profN) { window.__profN = 0; window.__prof = { hud: 0, lbl: 0, draw: 0, other: 0 }; window.__profT0 = 0; }
    // هل الصفحة مرئية ومتمركزة؟ لو مش كده، كروم بيخنق requestAnimationFrame لـ١ فريم/ثانية
    if (!window.__visDone && performance.now() > 9000) {
      window.__visDone = 1;
      console.log('LBCON VIS state=' + document.visibilityState + ' focus=' + document.hasFocus() +
        ' w=' + window.innerWidth + ' h=' + window.innerHeight + ' dpr=' + (window.devicePixelRatio || 1));
      // حلقة بالـtimer: لو دي سريعة والـrAF بطيء، يبقى الخنق من المحرك مش من الكود
      var _tn = 0, _ts0 = performance.now();
      var _ti = setInterval(function () {
        _tn++;
        if (_tn % 5 === 0) { try { renderer.render(scene, camera); } catch (e) { __lbErr('timerloop', e); } }
        if (performance.now() - _ts0 > 3000) {
          clearInterval(_ti);
          console.log('LBCON TIMERLOOP ticks=' + _tn + ' ms=' + Math.round(performance.now() - _ts0));
        }
      }, 0);
    }
    if (!window.__benchDone && performance.now() > 12000) {
      window.__benchDone = 1;
      try {
        var _t0 = performance.now();
        for (var _b = 0; _b < 20; _b++) renderer.render(scene, camera);
        var _ms = performance.now() - _t0;
        console.log('LBCON BENCH frames=20 ms=' + Math.round(_ms) + ' fps=' + (20000 / _ms).toFixed(1));
      } catch (e) { __lbErr('bench', e); }
    }
    if (!window.__fpsT0 && performance.now() > 12000) { window.__fpsT0 = performance.now(); window.__fpsN = 0; window.__fpsDone = 0; }
    if (window.__fpsT0 && !window.__fpsDone) {
      window.__fpsN++;
      var _el = performance.now() - window.__fpsT0;
      if (_el >= 3000) {
        window.__fpsDone = 1;
        var _f = (window.__fpsN * 1000 / _el);
        console.log('LBCON FPS3 ' + _f.toFixed(1) + ' frames=' + window.__fpsN + ' ms=' + Math.round(_el));
        fpsPaint(_f.toFixed(1));
      }
    }
    if (LB_MODE === 'perf') { perfFpsFrames++; var _n = performance.now(); if (_n - perfFpsT0 >= 2000) { console.log('LBCON FPS ' + (perfFpsFrames * 1000 / (_n - perfFpsT0)).toFixed(1) + ' t=' + Math.round(_n)); perfFpsFrames = 0; perfFpsT0 = _n; } }
    if (!bootDone) {
      bootDone = true;
      console.log('LBCON BOOTTIME first_frame_ms=' + Math.round(performance.now()) +
        ' dom=' + Math.round(performance.now() - (window.__lbT0 || 0)) +
        ' tex=' + (window.__texDone || 0) + '/' + (window.__texTotal || 0));
      shootHash();
      // أول فريم: نلف الكاميرا تبقى في نفس ناحية الأرض، فالأرض تطلع في الكادر الافتراضي
      // (كانت بتقع فوق حرف الشاشة ومدفونة ورا الهيدر).
      try {
        var _e0 = bodyMesh('earth');
        console.log('LBCON BOOT theta0=' + theta.toFixed(3) + ' earthMesh=' + (!!_e0) + ' zoomed=' + userZoomed);
        if (_e0 && !userZoomed) {
          var _wp = _e0.getWorldPosition(new THREE.Vector3());
          theta = Math.atan2(_wp.x - target.x, _wp.z - target.z);
          // نقرّب مركز المشهد ناحية الأرض شوية عشان تبان في وسط الكادر مش على الحرف
          // الأرض قدام الكاميرا بزاوية ≈ atan(نصف قطر المدار / camR) تحت المركز — نميل الكاميرا بنفس الزاوية
          var _orbR = Math.sqrt(_wp.x * _wp.x + _wp.z * _wp.z);
          pitchBias = Math.min(0.6, 1.6 * _orbR / Math.max(0.5, camR));
          console.log('LBCON BOOT theta1=' + theta.toFixed(3) + ' pitch=' + pitchBias.toFixed(3) + ' orbR=' + _orbR.toFixed(2));
        }
      } catch (e) { __lbErr('c13', e);}
      var bEl = document.getElementById('boot');
      if (bEl) {
        bEl.classList.add('gone');
        setTimeout(function () { if (bEl.parentNode) bEl.parentNode.removeChild(bEl); }, 420);
      }
    }
    if (mode === 'cosmos') updateLabels();
  }

  var lastClock = '';
  function updateHUD() {
    var s = speed === 0 ? 'موقف' : (speed < 0 ? '◀ ×' + ar(-speed) : '×' + ar(speed));
    if (speedEl.textContent !== s) speedEl.textContent = s;
    var c;
    if (simDays < 365.25) c = 'مرّ ' + ar(Math.round(simDays)) + ' يوم';
    else c = 'مرّ ' + ar((simDays / 365.25).toFixed(1)) + ' سنة';
    if (c !== lastClock) { clockEl.textContent = c; lastClock = c; }
  }

  /* تشخيص الأداء: خطوة جودة كل ٢٠٠ فريم، واسمها بيتسجل عشان نعرف أنهي واحدة جابت الفرق */
  var PERF_PH = [
    { n: 'base', f: function () {} },
    { n: 'pr075', f: function () { renderer.setPixelRatio(0.75); } },
    { n: 'pr050', f: function () { renderer.setPixelRatio(0.5); } },
    { n: 'noglow', f: function () { if (glow) glow.visible = false; } },
    { n: 'nostars', f: function () { if (starSphere) starSphere.visible = false; } },
    { n: 'norender', f: function () { perfNoRender = true; } }
  ];
  var perfI = 0, perfFrames = 0, perfOn = false, perfNoRender = false, perfStarted = false;
  var perfFpsFrames = 0, perfFpsT0 = performance.now();
  function perfStart() {
    if (perfStarted) return;
    perfStarted = true; perfOn = true;
    console.log('LBCON PHASE start calls=' + renderer.info.render.calls + ' tris=' + renderer.info.render.triangles + ' t=' + Math.round(performance.now()));
  }
  function perfTick() {
    if (!perfOn) return;
    if (++perfFrames < 200) return;
    perfFrames = 0;
    if (perfI >= PERF_PH.length) { perfOn = false; return; }
    var ph = PERF_PH[perfI++];
    try { ph.f(); } catch (e) { __lbErr('c14', e);}
    console.log('LBCON PHASE ' + ph.n + ' calls=' + renderer.info.render.calls + ' tris=' + renderer.info.render.triangles + ' t=' + Math.round(performance.now()));
  }

  var lastZoomNote = 0;
  function zoomLimitNote() {
    var fb = byId[focusId];
    if (!fb || !fb.tex_src || !fb.tex_src.m_per_px) return;
    var now = Date.now();
    if (now - lastZoomNote < 4000) return;
    lastZoomNote = now;
    toast('أقصى تفاصيل متاحة على ' + fb.name + ': ' + ar(fb.tex_src.m_per_px.toLocaleString('en-US')) + ' متر لكل بكسل');
  }
  function bindInput() {
    if (LB_MODE === 'perf') perfStart();
    stage.addEventListener('pointerdown', function (e) {
      dragging = true; lx = e.clientX; ly = e.clientY; stage.dataset.moved = '0';
      spinBody = null;
      if ((mode === 'simple' || mode === 'real') && focusId !== 'sun' && byId[focusId]) {
        var rc = cv.getBoundingClientRect();
        var vv = new THREE.Vector2(((e.clientX - rc.left) / rc.width) * 2 - 1, -((e.clientY - rc.top) / rc.height) * 2 + 1);
        var rr = new THREE.Raycaster(); rr.setFromCamera(vv, camera);
        var hh = rr.intersectObjects(meshes, false);
        if (hh.length && hh[0].object.userData.id === focusId) { spinBody = byId[focusId]; lastSpinX = e.clientX; }
      }
    });
    stage.addEventListener('pointermove', function (e) {
      if (!dragging) return;
      var dx = e.clientX - lx, dy = e.clientY - ly;
      if (Math.abs(dx) + Math.abs(dy) > 6) stage.dataset.moved = '1';
      if (spinBody) {
        spinBody._spin = (spinBody._spin || 0) + (e.clientX - lastSpinX) * 0.012;
        lastSpinX = e.clientX; lx = e.clientX; ly = e.clientY;
        return;
      }
      theta -= dx * 0.006;
      phi = Math.max(0.18, Math.min(Math.PI - 0.18, phi - dy * 0.006));
      lx = e.clientX; ly = e.clientY;
    });
    window.addEventListener('pointerup', function (e) {
      dragging = false;
      if (spinBody) { spinBody = null; return; }
      if (stage.dataset.moved === '1') return;
      pick(e.clientX, e.clientY);
    });
    stage.addEventListener('wheel', function (e) {
      e.preventDefault();
      var _zmin = minZoom();
      camRTarget = Math.max(_zmin, Math.min(maxZoom(), camRTarget * (1 + (e.deltaY > 0 ? 0.12 : -0.12))));
      if (camRTarget <= _zmin * 1.001) zoomLimitNote();
      userZoomed = true; fly = null;
    }, { passive: false });
    var pinch = 0;
    stage.addEventListener('touchmove', function (e) {
      if (e.touches.length === 2) {
        var d = Math.hypot(e.touches[0].clientX - e.touches[1].clientX,
                           e.touches[0].clientY - e.touches[1].clientY);
        if (pinch) { var _zm = minZoom(); camRTarget = Math.max(_zm, Math.min(maxZoom(), camRTarget * (pinch / d))); if (camRTarget <= _zm * 1.001) zoomLimitNote(); }
        pinch = d; fly = null;
      }
    }, { passive: true });
    stage.addEventListener('touchend', function () { pinch = 0; });
  }

  var dragging = false, lx = 0, ly = 0, spinBody = null, lastSpinX = 0;
  function minZoom() {
    if (mode === 'deepsky') return 0.00004;
    if (mode === 'galaxies') return 0.0012;
    // 2.9 — أقرب مسافة بقت مربوطة بنصف قطر الجسم المختار، مش رقم ثابت
    var fb = byId[focusId];
    if ((mode === 'simple' || mode === 'real') && fb && fb.radius_km && fb.id !== 'sun') {
      // حد التقريب بيتحدد بدقة الخريطة الحقيقية، مش برقم في الكود:
      // بنوقف عند المسافة اللي عرض الجسم فيها بيساوي عدد بكسل الخريطة.
      var r = bodyRadius(fb);
      // جسم مالوش خريطة حقيقية (إيريس، هاوميا، ماكيماكي...) مينفعش نقرّب عليه: مش هنخترع تفاصيل.
      // بنوقف على مسافة تخليه قرص واضح بلونه، واللوحة بتقول للمستخدم إن مفيش صورة حقيقية.
      if (!fb.tex) return Math.max(1e-7, r * 6.5);
      var tw = (fb.tex_src && fb.tex_src.tex_w) || 1024;
      var H = (renderer && renderer.domElement) ? renderer.domElement.height : 1080;
      var halfTan = Math.tan(45 * Math.PI / 360);
      var tanHalf = (tw / H) * halfTan;
      if (tanHalf > 0 && tanHalf < 0.95) {
        var dmin = r / Math.sin(Math.atan(tanHalf));
        return Math.max(1e-7, Math.max(dmin, r * 1.02));
      }
      return Math.max(1e-7, r * 1.03);
    }
    if (mode === 'real') return 0.03;
    return 0.02;
  }
  function maxZoom() {
    if (mode === 'deepsky') return 400000;
    if (mode === 'galaxies') return 400;
    return compressed ? 60 : 460;
  }

  function pick(cx, cy) {
    var r = cv.getBoundingClientRect();
    var v = new THREE.Vector2(((cx - r.left) / r.width) * 2 - 1, -((cy - r.top) / r.height) * 2 + 1);
    var ray = new THREE.Raycaster();
    ray.setFromCamera(v, camera);
    if (mode === 'cosmos') {
      if (!starPoints) return;
      ray.params.Points.threshold = Math.max(0.3, camR * 0.07);
      var hs = ray.intersectObject(starPoints, false);
      if (hs.length) travelToStar(hs[0].index);
      return;
    }
    if (mode === 'deepsky') {
      var hd = ray.intersectObjects(deepSprites, false);
      if (hd.length) travelToDeep(hd[0].object.userData.i);
      return;
    }
    if (mode === 'galaxies') {
      var hg = ray.intersectObjects(galSprites, false);
      if (hg.length) travelToGalaxy(hg[0].object.userData.i);
      return;
    }
    var hits = ray.intersectObjects(meshes, false);
    if (hits.length) { sfx(720, 0.16); travelTo(hits[0].object.userData.id); }
  }

  function travelTo(id) {
    sfx(300, 0.30);
    var body = byId[id];
    if (!body) return;
    if (id !== 'sun' && body.a) {
      var wp = worldPos(id);
      if (wp.lengthSq() > 1e-9) theta = Math.atan2(-wp.x, -wp.z);
      phi = Math.min(1.15, Math.max(0.75, phi));
    }
    var toR = Math.max(mode === 'real' ? 0.0025 : 0.12, bodyRadius(body) * 3.2);
    BODIES.forEach(function (x) { if (x.parent === id) toR = Math.max(toR, fitDistance(satDist(x) + bodyRadius(x))); });
    fly = { t0: performance.now(), dur: 1500, fromR: camR, toR: toR };
    focusId = id;
    Array.prototype.forEach.call(chips.children, function (c) { c.classList.toggle('on', c.dataset.id === id); });
    centerInRow(chips.querySelector('.on'));
    renderFacts(body);
    hideTravel();
  }

  function travelHome() {
    if (mode === 'cosmos' || mode === 'galaxies' || mode === 'deepsky') {
      focusStar = null; focusGal = null;
      hideTravel();
      showSolar();
      return;
    }
    fly = { t0: performance.now(), dur: 1500, fromR: camR, toR: homeDist() };
    focusId = 'sun';
    Array.prototype.forEach.call(chips.children, function (c) { c.classList.toggle('on', c.dataset.id === 'sun'); });
    centerInRow(chips.querySelector('.on'));
    renderFacts(byId.sun);
    hideTravel();
  }

  function focus(id) { travelTo(id); }

  // 2.6: 'nearest', not 'center'. Centering the active body on load pushed the fifth chip off the left
  // edge, so the row looked cut mid-word. This still brings an off-screen chip into view when one is chosen.
  function centerInRow(el) {
    if (!el) return;
    try { el.scrollIntoView({ inline: 'nearest', block: 'nearest', behavior: 'smooth' }); } catch (e) { __lbErr('c15', e);}
  }
  document.addEventListener('click', function (e) {
    var el = e.target && e.target.closest ? e.target.closest('#tabs .tab, #chips .chip') : null;
    if (el) centerInRow(el);
  }, true);

  function showFlat(b) {
    photo.style.display = 'block';
    photo.src = b.img;
    cv.style.display = 'none';
    hint.textContent = 'صورة من ناسا';
  }

  function texFallback() {
    if (glBroken || texFail.length !== 1) return;
    glBroken = true;
    cv.style.display = 'none';
    photo.style.display = 'block';
    nogl.style.display = 'block';
    nogl.textContent = 'الخرائط مش بتحمّل على الجهاز ده — بتشوف صورة ناسا للجسم.';
    showFlat(byId[focusId]);
  }

  function updateModeLabel() {
    if (!modeLabel) return;
    if (mode === 'deepsky') {
      var gn = deepGroup === 'bh' ? 'الثقوب السوداء' : (deepGroup === 'qso' ? 'الكوازارات' : 'السدم والعناقيد');
      modeLabel.textContent = 'المستوى: الفضاء السحيق — قسم ' + gn + ' · ' + ar(deepIdx.length) + ' جسم في مواضعه الحقيقية. دوس على أي جسم.';
      return;
    }
    if (mode === 'galaxies') {
      modeLabel.textContent = 'المستوى: المجرات — كل وحدة = مليون سنة ضوئية · ' + ar(D.galaxies.length) + ' جسم في مواضعه الحقيقية. دوس على أي مجرة.';
      return;
    }
    if (mode === 'cosmos') {
      modeLabel.textContent = 'المستوى: الجوار — كل وحدة = سنة ضوئية · ' + ar(D.stars.length) + ' جسم داخل ٢٠ سنة ضوئية، في مواضعها الحقيقية. دوس على أي نجمة.';
      return;
    }
    if (mode === 'real') {
      modeLabel.textContent = 'مسافات وأحجام حقيقية ١٠٠٪ · عشان كده الكواكب نقط صغيرة';
    } else if (compressed) {
      modeLabel.textContent = '';
      modeLabel.appendChild(document.createTextNode('عرض مضغوط: المسافات والأحجام مكبّرة · «المقياس» للوضع الحقيقي'));
      var _lz0 = document.createElement('button');
      _lz0.type = 'button';
      _lz0.textContent = 'الأحجام الحقيقية ←';
      _lz0.style.cssText = 'background:none;border:0;color:#8b83c7;font:inherit;font-size:11.5px;text-decoration:underline;padding:2px 6px;margin-inline-start:4px';
      _lz0.addEventListener('click', function () { showSizes(); });
      modeLabel.appendChild(_lz0);
    } else {
      modeLabel.textContent = '';
      modeLabel.appendChild(document.createTextNode('مسافات حقيقية · الأحجام مكبّرة للعرض · دوس على أي جسم'));
      var _lz = document.createElement('button');
      _lz.type = 'button';
      _lz.textContent = 'الأحجام الحقيقية ←';
      _lz.style.cssText = 'background:none;border:0;color:#8b83c7;font:inherit;font-size:11.5px;text-decoration:underline;padding:2px 6px;margin-inline-start:4px';
      _lz.addEventListener('click', function () { showSizes(); });
      modeLabel.appendChild(_lz);
    }
  }

  function setMode(m) {
    if (mode !== m) sfx(480, 0.12);
    mode = m;
    var nsEl = document.getElementById('nebstrip');
    if (nsEl && m !== 'deepsky') { nsEl.style.display = 'none'; document.body.classList.remove('nebon'); }
    var modeBtn = document.getElementById('mode');
    modeBtn.style.display = (m === 'cosmos' || m === 'galaxies' || m === 'deepsky') ? 'none' : '';
    modeBtn.textContent = m === 'real' ? 'الوضع الحقيقي' : 'الوضع المبسط';
    var chipsEl = document.getElementById('chips');
    if (chipsEl) chipsEl.style.display = (m === 'cosmos' || m === 'galaxies' || m === 'deepsky') ? 'none' : '';
    var dgEl = document.getElementById('dgroups');
    if (dgEl) dgEl.style.display = (m === 'deepsky') ? 'flex' : 'none';
    var hudEl = document.getElementById('hud');
    if (hudEl) hudEl.style.display = (m === 'cosmos' || m === 'galaxies' || m === 'deepsky') ? 'none' : '';
    var hb = document.getElementById('home');
    if (hb) hb.textContent = (m === 'cosmos' || m === 'galaxies' || m === 'deepsky') ? '↩ رجوع' : '↩ المجموعة الشمسية';
    if (m === 'cosmos') { buildCosmos(); camRTarget = 52; }
    else if (m === 'galaxies') { buildGalaxies(); camRTarget = fitDistance(58); }
    else if (m === 'deepsky') { buildDeepSky(); buildNebStrip(); camRTarget = deepFit(); target.copy(deepCentroid); applyDeepLayout(); }
    else { buildScene(); camRTarget = solarFit(); }
    userZoomed = false;
    if (Math.abs(camRTarget - camR) > camR * 0.8) camR = camRTarget;
    fly = null;
    updateModeLabel();
  }

  function renderFacts(b) {
    bname.textContent = b.name;
    var meta = [];
    if (b.id !== 'sun') {
      if (b.parent && byId[b.parent]) {
        meta.push('زمن الدورة حول ' + byId[b.parent].name + ': ' + ar(b.period) + ' يوم أرضي');
        meta.push('زمن الدورة حول الشمس: ' + ar(byId[b.parent].period) + ' يوم أرضي');
      } else {
        meta.push('زمن الدورة حول الشمس: ' + ar(b.period) + ' يوم أرضي');
      }
      meta.push('نصف القطر المتوسط: ' + ar(b.radius_km.toLocaleString('en-US')) + ' كم');
      if (b.a) meta.push('بُعد المدار: ' + ar(+b.a.toFixed(5)) + ' وحدة فلكية');
    } else {
      meta.push('نصف القطر المتوسط: ' + ar(b.radius_km.toLocaleString('en-US')) + ' كم');
    }
    if (b.parent) meta.push('مدار ' + b.name + ' مرسوم مكبّر للعرض — المسافة الحقيقية ' +
      ar(Math.round(b.a * 149597870.7).toLocaleString('en-US')) + ' كم من ' + (byId[b.parent] ? byId[b.parent].name : ''));
    
    // خريطة الجسم: اسمها وجهاز التصوير ودقتها الحقيقية بالمتر لكل بكسل، والرابط الرسمي
    var texLine = '';
    if (b.tex_src) {
      var ts = b.tex_src;
      texLine = '<div class="texsrc">الخريطة: <b>' + esc(ts.name) + '</b> · التصوير: ' + esc(ts.inst) +
        (ts.m_per_px ? (' · دقة الخريطة: ' + ar(ts.m_per_px.toLocaleString('en-US')) + ' متر لكل بكسل') : '') +
        ' · <a href="' + esc(ts.url) + '" target="_blank" rel="noopener">المصدر الرسمي</a></div>';
    } else {
      texLine = '<div class="texsrc">مفيش خريطة حقيقية منشورة للجسم ده — بيترسم بلون واحد، والتقريب عليه متوقف عند حد معيّن عشان مايبقاش كورة فاضية مكبّرة.</div>';
    }
    bmeta.innerHTML = meta.map(function (x) { return '<div>' + x + '</div>'; }).join('') + texLine;
    // «انزل للسطح»: نزول متصل من الكرة لخريطة شوارع حقيقية — للأرض بس دلوقتي (فيها تايلز شوارع).
    // لو التايلز فشلت، الكرة بتفضل زي ما هي — الطبقة بتقفل لوحدها ومفيش شاشة بيضا.
    if (b.id === 'earth' && window.LBMap) {
      var sb = document.createElement('button');
      sb.type = 'button';
      sb.id = 'surfbtn';
      sb.textContent = '⤓ انزل للسطح — شوارع وأسماء مدن';
      sb.style.cssText = 'margin:10px 0 2px;width:100%;border:1px solid #8f83ff55;background:#2a2450;color:#e8e6ff;font:inherit;font-size:13.5px;border-radius:12px;padding:11px';
      sb.addEventListener('click', function () { window.LBMap.open(30.9706, 31.1667, 14); });
      bmeta.appendChild(sb);
      var sh = document.createElement('div');
      sh.className = 'texsrc';
      sh.textContent = 'الخريطة من تايلز OpenStreetMap عن طريق CARTO، وصور القمر الصناعي من Esri — بتتنزّل وقت العرض ومحتاجة نت.';
      bmeta.appendChild(sh);
    }
    factsEl.innerHTML = '';
    b.facts.forEach(function (f) {
      var li = document.createElement('li');
      var p = document.createElement('p'); p.textContent = ar(f.t); li.appendChild(p);
      var a = document.createElement('a'); a.textContent = 'المصدر: ' + f.s; a.href = f.u; li.appendChild(a);
      factsEl.appendChild(li);
    });
    video.href = b.video || D.channel;
    video.textContent = b.video ? '▶ شوف الفيديو على القناة' : '▶ القناة على يوتيوب';
    if (window.lbBodyVideo) window.lbBodyVideo(b);
  }

  BODIES.forEach(function (b) {
    var c = document.createElement('button');
    c.className = 'chip' + (b.id === 'sun' ? ' on' : '');
    c.dataset.id = b.id;
    c.textContent = b.name;
    c.onclick = function () { travelTo(b.id); };
    chips.appendChild(c);
  });

  // travel list: every body plus the deep-sky objects from the space tab
  function buildTravelList() {
    if (!travelList) return;
    travelList.innerHTML = '<div class="tl-head">سافر إلى</div>';
    var g1 = document.createElement('div'); g1.className = 'tl-group';
    BODIES.forEach(function (b) {
      var btn = document.createElement('button');
      btn.className = 'tl-item';
      btn.textContent = b.name;
      btn.onclick = function () { showSolar(); travelTo(b.id); };
      g1.appendChild(btn);
    });
    travelList.appendChild(g1);
    var g2 = document.createElement('div'); g2.className = 'tl-group';
    D.stars.slice(0, 24).forEach(function (st, i) {
      var btn = document.createElement('button');
      btn.className = 'tl-item';
      btn.textContent = starName(st);
      btn.onclick = function () {
        sfx(560, 0.09);
        if (mode !== 'cosmos') { showCosmos(); }
        travelToStar(i);
      };
      g2.appendChild(btn);
    });
    travelList.appendChild(g2);
  }
  function showTravel() { travelList.style.display = 'block'; }
  function hideTravel() { travelList.style.display = 'none'; }
  document.getElementById('travelbtn').onclick = function () {
    if (travelList.style.display === 'block') hideTravel(); else showTravel();
  };
  document.getElementById('mode').onclick = function () { setMode(mode === 'simple' ? 'real' : 'simple'); };
  document.getElementById('home').onclick = function () { sfx(400, 0.18); travelHome(); };

  var SPEEDS = [0.5, 1, 30, 365, 3650];
  var playEl = document.getElementById('play');
  function paintPlay() {
    playEl.textContent = playing ? '⏸' : '▶';
    playEl.classList.toggle('on', playing);
  }
  playEl.onclick = function () { playing = !playing; sfx(playing ? 660 : 480, 0.09); paintPlay(); };
  document.getElementById('spd').onclick = function () {
    sfx(560, 0.08);
    var i = SPEEDS.indexOf(Math.abs(speed));
    speed = SPEEDS[(i + 1) % SPEEDS.length] * (speed < 0 ? -1 : 1);
    playing = true; paintPlay();
  };
  document.getElementById('revbtn').onclick = function () {
    sfx(420, 0.10);
    speed = -speed;
    this.textContent = speed < 0 ? 'الزمن: للخلف' : 'الزمن: للأمام';
    playing = true; paintPlay();
  };
  function mark(btn) { if (btn && btn.classList) btn.classList.add('on'); }

  var GRAV = [['الشمس', 274], ['عطارد', 3.7], ['الزهرة', 8.9], ['الأرض', 9.8], ['القمر', 1.6],
    ['المريخ', 3.7], ['المشتري', 23.1], ['زحل', 9.0], ['أورانوس', 8.7], ['نبتون', 11.0], ['بلوتو', 0.6]];

  function renderYearDay() {
    var out = document.getElementById('ylist');
    if (!out) return;
    out.innerHTML = '';
    BODIES.forEach(function (b) {
      if (b.parent || !b.a || b.a <= 0) return;
      var yr = b.period / 365.25;
      var yrTxt = yr >= 1 ? arNum(yr, yr >= 100 ? 0 : 2).replace(/\u066B[٠0]+$/, '') + ' سنة أرضية' : arNum(b.period, 1).replace(/\u066B[٠0]+$/, '') + ' يوم';
      var dh = Math.abs(b.rot_h || 0);
      var tsid = dh / 24;                       // sidereal day, Earth days
      var tsol = tsid;                          // solar day = 1/|1/Tsid_signed - 1/Torbit| (signed: retrograde counts negative)
      if (b.period && tsid > 0) {
        var inv = Math.abs(1 / ((b.rot_h || 0) / 24) - 1 / b.period);
        if (inv > 1e-9) tsol = 1 / inv;
      }
      function trim0(x) { return String(x).replace(/\u066B[٠0]+$/, ''); }   // 24.0 -> 24, keeps 58.65
      function dayTxt(v) {
        // enough decimals to keep the two days apart: Pluto is 6.387 sidereal and 6.387 solar
        if (v >= 2) return trim0(arNum(v, v < 10 ? 3 : 2)) + ' يوم أرضي';
        var h = v * 24;
        return trim0(arNum(h, h < 10 ? 2 : 1)) + ' ساعة';
      }
      var retro = (b.rot_h || 0) < 0;
      var li = document.createElement('li');
      // one fact per line, so a unit never wraps in the middle
      var yhtml = '<span>' + b.name + '</span><b>'
        + '<i>سنة: ' + yrTxt + '</i>'
        + '<i>يوم نجمي: ' + dayTxt(tsid) + '</i>'
        + '<i>يوم شمسي: ' + dayTxt(tsol) + '</i>'
        + (retro ? '<i class="retro">دوران عكسي</i>' : '')
        + '</b>';
      li.innerHTML = yhtml.replace(/\./g, '\u066B');   // one decimal separator everywhere: U+066B, never a Latin dot
      out.appendChild(li);
    });
  }

  function renderTemps() {
    var out = document.getElementById('tlist');
    if (!out) return;
    out.innerHTML = '';
    BODIES.forEach(function (b) {
      if (b.temp_c === undefined || b.temp_c === null) return;
      var li = document.createElement('li');
      li.innerHTML = '<span>' + b.name + '</span><b>' + arNum(b.temp_c, 0) + ' °م</b>';
      out.appendChild(li);
    });
  }

  function renderWeights() {
    var el = document.getElementById('kg');
    if (!el) return;
    var kg = parseFloat(fromAr(el.value)) || 0;
    var out = document.getElementById('wlist');
    out.innerHTML = '';
    GRAV.forEach(function (b) {
      var w = kg * b[1] / 9.8;
      var li = document.createElement('li');
      li.innerHTML = '<span>' + b[0] + '</span><b>' + arNum(w, 1, true) + ' كجم</b>';
      out.appendChild(li);
    });
    var g = document.getElementById('gline');
    if (g) g.textContent = 'جاذبية كل جسم بالنسبة للأرض: ' + GRAV.map(function (b) { return b[0] + ' ' + arNum(b[1] / 9.8, 2) + '×'; }).join(' · ');
  }


  // layout v2: options menu + collapsible bottom sheet
  (function () {
    var more = document.getElementById('more'), tools = document.getElementById('tools');
    var grab = document.getElementById('grab'), sheet = document.getElementById('sheet');
    if (more && tools) more.onclick = function (e) {
      e.stopPropagation();
      tools.classList.toggle('show');
    };
    if (tools) tools.addEventListener('click', function () { tools.classList.remove('show'); });
    if (grab && sheet) grab.onclick = function () { sheet.classList.toggle('open'); };
    var ab = document.getElementById('audiobtn');
    if (ab) ab.onclick = function () {
      initAudio();
      if (!audioCtx) { ab.textContent = 'الصوت غير مدعوم'; return; }
      if (audioCtx.state === 'suspended') audioCtx.resume();
      musicMood = (musicMood + 1) % 3;
      musicOn = musicMood > 0;
      musicGain.gain.cancelScheduledValues(audioCtx.currentTime);
      musicGain.gain.setValueAtTime(Math.max(0.0001, musicGain.gain.value), audioCtx.currentTime);
      musicGain.gain.linearRampToValueAtTime(musicOn ? 1 : 0.0001, audioCtx.currentTime + 1.2);
      if (musicLP) musicLP.frequency.setTargetAtTime(musicMood === 2 ? 480 : 950, audioCtx.currentTime, 0.4);
      var padMs = musicMood === 2 ? 18000 : 12000;
      if (padTimer) { clearInterval(padTimer); padTimer = null; }
      if (musicOn) padTimer = setInterval(padStep, padMs);
      ab.textContent = musicMood === 0 ? 'الصوت: مطفأ' : (musicMood === 2 ? 'الموسيقى: عميقة' : 'الموسيقى: هادية');
      if (musicOn) sfx(520, 0.14);
    };
    document.addEventListener('click', function (e) {
      var t = e.target;
      if (!t || !t.closest) return;
      if (t.closest('#chips .chip')) sfx(700, 0.09);
      else if (t.closest('#tab-solar, #tab-cosmos, #tab-galaxies, #tab-deepsky')) sfx(560, 0.10);
    }, true);
    var fa = document.getElementById('fitall');
    if (fa) fa.onclick = function () {
      userZoomed = true; fly = null;
      fly = { t0: performance.now(), dur: 1500, fromR: camR, toR: fitDistance(dispDist(72)) };
      if (tools) tools.classList.remove('show');
    };
    var sc = document.getElementById('scalebtn');
    if (sc) sc.onclick = function () {
      compressed = !compressed;
      sc.textContent = compressed ? 'المقياس: مضغوط (تقريبي)' : 'المقياس: واقعي';
      var ap = document.getElementById('approx');
      if (ap) ap.style.display = compressed ? 'block' : 'none';
      setMode(mode);
    };
    document.addEventListener('pointerdown', function (e) {
      if (tools && tools.classList.contains('show') && !tools.contains(e.target) && e.target !== more) tools.classList.remove('show');
    });
  })();

  function showSims() {
    document.body.classList.add('simson');
    ['hud', 'stage', 'modelabel', 'chips', 'tools', 'travellist'].forEach(function (id) {
      var el = document.getElementById(id); if (el) el.style.display = 'none';
    });
    var mn = document.querySelector('main'); if (mn) mn.style.display = 'none';
    document.getElementById('sims').style.display = 'block';
    ['tab-solar', 'tab-cosmos', 'tab-galaxies', 'tab-deepsky'].forEach(function (id) { document.getElementById(id).classList.remove('on'); });
    document.getElementById('tab-sims').classList.add('on');
    renderWeights(); renderYearDay(); renderTemps();
  }

  function showMissions() {
    hideSims();
    document.body.classList.add('simson');
    ['hud', 'stage', 'modelabel', 'chips', 'tools', 'travellist'].forEach(function (id) {
      var el = document.getElementById(id); if (el) el.style.display = 'none';
    });
    var mn = document.querySelector('main'); if (mn) mn.style.display = 'none';
    var ms = document.getElementById('missions'); if (ms) ms.style.display = 'block';
    ['tab-solar', 'tab-cosmos', 'tab-galaxies', 'tab-deepsky', 'tab-sims'].forEach(function (id) {
      var t = document.getElementById(id); if (t) t.classList.remove('on');
    });
    document.getElementById('tab-missions').classList.add('on');
  }

  // شاشة الأحجام: كل جسم بنفس المقياس الحقيقي. المرجع قطر الأرض، والأرقام جانب كل جسم
  // هي نفس نسبة قطره بالظبط — مفيش تقدير ولا تكبير.
  function renderSizes() {
    var el = document.getElementById('szlist'); if (!el) return;
    var EARTH_KM = 6371;
    var order = ['jupiter', 'saturn', 'uranus', 'neptune', 'earth', 'venus', 'mars', 'mercury', 'moon'];
    // أوسع جسم (المشتري) لازم يدخل الشاشة، والباقي على نفس المقياس بالظبط — عشان الشاشة الواحدة
    // تعرض المشتري وعطارد مع بعض فيقدر الواحد يشوف النسبة بعينه
    var maxPx = Math.max(280, Math.min(560, (window.innerWidth || 1080) - 140));
    var scale = maxPx / (69911 / EARTH_KM);
    var html = '<div class="szrow"><div class="szmeta"><div class="szname">المرجع: قطر الأرض</div>'
      + '<div class="sznum">' + ar(Math.round(EARTH_KM * 2).toLocaleString('en-US')) + ' كم — الخط ده طوله بالظبط قطر الأرض على الشاشة</div>'
      + '<div class="szref" style="width:' + scale.toFixed(2) + 'px;height:4px;background:#846bff;border-radius:2px;margin:10px auto 4px"></div>'
      + '<div class="sznum">الخط الأصفر ده طوله بالظبط قطر الأرض</div></div></div>';
    order.forEach(function (id) {
      var b = byId[id]; if (!b) return;
      var ratio = b.radius_km / EARTH_KM;
      // الحجم بالبكسل بكسر عشري عشان النسبة تطلع مضبوطة، والرقم المطبوع مدوّر للقراءة
      var dExact = ratio * scale;
      var d = dExact.toFixed(2);
      var col = b.col || '#888888';
      var tex = b.tex ? ('background-image:url(' + b.tex + ');background-size:cover;background-position:center;') : '';
      var ring = '';
      if (id === 'saturn') {
        var rw = (dExact * 2.35).toFixed(1);
        ring = '<div class="szring" style="width:' + rw + 'px;height:' + rw + 'px"></div>';
      }
      html += '<div class="szrow"><div class="szmeta"><div class="szname">' + b.name + '</div>'
        + '<div class="sznum">القطر ' + ar(Math.round(b.radius_km * 2).toLocaleString('en-US')) + ' كم · '
        + ar(ratio.toFixed(2)) + ' × قطر الأرض</div>'
        + (id === 'saturn' ? '<div class="sznote">الحلقات مش على المقياس</div>' : '')
        + '</div>'
        + '<div class="szwrap">' + ring
        + '<div class="szball" style="width:' + d + 'px;height:' + d + 'px;' + tex
        + 'background-color:' + col + '"></div></div></div>';
    });
    el.innerHTML = html;
    var sunEl = document.getElementById('szsun');
    var sun = byId.sun;
    if (sunEl && sun) {
      var sr = sun.radius_km / EARTH_KM;
      sunEl.textContent = 'الشمس أكبر ' + ar(sr.toFixed(1)) + ' مرة من الأرض. على نفس المقياس قطرها يبقى '
        + ar((sr / (69911 / EARTH_KM)).toFixed(0)) + ' أضعاف عرض الشاشة — فمكانها لوحدها، ومش هنجبر المقياس عشان تدخل.';
    }
  }

  function showSizes() {
    hideSims();
    document.body.classList.add('simson');
    ['hud', 'stage', 'modelabel', 'chips', 'tools', 'travellist'].forEach(function (id) {
      var el = document.getElementById(id); if (el) el.style.display = 'none';
    });
    var mn = document.querySelector('main'); if (mn) mn.style.display = 'none';
    document.getElementById('sizes').style.display = 'block';
    ['tab-solar', 'tab-cosmos', 'tab-galaxies', 'tab-deepsky', 'tab-sims', 'tab-missions'].forEach(function (id) {
      var el = document.getElementById(id); if (el) el.classList.remove('on');
    });
    document.getElementById('tab-sizes').classList.add('on');
    renderSizes();
  }

  function hideSims() {
    document.body.classList.remove('simson');
    var sm = document.getElementById('sims');
    if (sm) sm.style.display = 'none';
    var sz = document.getElementById('sizes');
    if (sz) sz.style.display = 'none';
    var ms = document.getElementById('missions');
    if (ms) ms.style.display = 'none';
    var tb = document.getElementById('tools');
    if (tb) tb.style.display = '';
  }

  function showSolar() {
    hideSims();
    ['hud', 'stage', 'chips', 'modelabel'].forEach(function (id) {
      var el = document.getElementById(id); if (el) el.style.display = '';
    });
    var mn = document.querySelector('main'); if (mn) mn.style.display = '';
    document.getElementById('tab-solar').classList.add('on');
    document.getElementById('tab-cosmos').classList.remove('on');
    document.getElementById('tab-galaxies').classList.remove('on');
    document.getElementById('tab-deepsky').classList.remove('on');
    hint.textContent = 'اسحب بإصبعك لتدوير المشهد · دوس على كوكب';
    if (mode !== 'simple' && mode !== 'real') setMode('simple');
    resize();
  }
  function showCosmos() {
    hideSims();
    ['hud', 'stage', 'modelabel'].forEach(function (id) {
      var el = document.getElementById(id); if (el) el.style.display = '';
    });
    var mn = document.querySelector('main'); if (mn) mn.style.display = '';
    document.getElementById('tab-cosmos').classList.add('on');
    document.getElementById('tab-solar').classList.remove('on');
    document.getElementById('tab-galaxies').classList.remove('on');
    document.getElementById('tab-deepsky').classList.remove('on');
    hint.textContent = 'اسحب لتدوير · اقرص للتقريب حتى تخرج من المجموعة الشمسية · دوس على نجمة';
    setMode('cosmos');
    resize();
  }
  function showDeepSky() {
    hideSims();
    ['hud', 'stage', 'modelabel'].forEach(function (id) {
      var el = document.getElementById(id); if (el) el.style.display = '';
    });
    var mn = document.querySelector('main'); if (mn) mn.style.display = '';
    ['tab-solar', 'tab-cosmos', 'tab-galaxies'].forEach(function (id) { document.getElementById(id).classList.remove('on'); });
    document.getElementById('tab-deepsky').classList.add('on');
    hint.textContent = 'اسحب لتدوير · اقرص للتقريب · دوس على أي جسم';
    setMode('deepsky');
    resize();
  }

  function showGalaxies() {
    hideSims();
    ['hud', 'stage', 'modelabel'].forEach(function (id) {
      var el = document.getElementById(id); if (el) el.style.display = '';
    });
    var mn = document.querySelector('main'); if (mn) mn.style.display = '';
    ['tab-solar', 'tab-cosmos'].forEach(function (id) { document.getElementById(id).classList.remove('on'); });
    document.getElementById('tab-galaxies').classList.add('on');
    document.getElementById('tab-deepsky').classList.remove('on');
    hint.textContent = 'اسحب لتدوير · اقرص للتقريب · دوس على مجرة';
    setMode('galaxies');
    resize();
  }
  document.getElementById('tab-solar').onclick = showSolar;
  document.getElementById('tab-cosmos').onclick = showCosmos;
  document.getElementById('tab-galaxies').onclick = showGalaxies;
  document.getElementById('tab-deepsky').onclick = showDeepSky;
  document.querySelectorAll('#tabs .tab').forEach(function (t) {
    t.addEventListener('click', function () { try { t.scrollIntoView({ inline: 'center', block: 'nearest', behavior: 'smooth' }); } catch (e) { __lbErr('c16', e);} });
  });
  ['neb', 'bh', 'qso'].forEach(function (g) {
    var b = document.getElementById('dg-' + g);
    if (!b) return;
    b.onclick = function () {
      deepGroup = g;
      ['neb', 'bh', 'qso'].forEach(function (x) {
        var e = document.getElementById('dg-' + x); if (e) e.classList.toggle('on', x === g);
      });
      buildDeepSky();
      buildNebStrip();
      camRTarget = deepFit(); camR = camRTarget; userZoomed = false;
      target.copy(deepCentroid);
      applyDeepLayout();
      updateModeLabel();
      sfx(600, 0.09);
    };
  });
  document.getElementById('tab-sims').onclick = showSims;
  var tsz = document.getElementById('tab-sizes');
  if (tsz) tsz.onclick = showSizes;
  window.addEventListener('resize', function () { if (document.getElementById('sizes').style.display === 'block') renderSizes(); });
  var tmEl = document.getElementById('tab-missions');
  if (tmEl) tmEl.onclick = showMissions;
  var kgEl = document.getElementById('kg');
  if (kgEl) kgEl.addEventListener('input', function () {
    // keep the field in Arabic-Indic digits: accept Latin input, show Arabic-Indic
    var conv = String(kgEl.value).replace(/[0-9]/g, function (c) { return '٠١٢٣٤٥٦٧٨٩'[+c]; });
    if (conv !== kgEl.value) kgEl.value = conv;
    renderWeights();
  });

  credits.innerHTML = '<div style="color:#7a739f;margin-bottom:6px">' + D.attr + '</div>' + 'المصادر والصور: ' + D.credits.map(function (c) {
    return '<a href="' + c.u + '" style="color:#636e92">' + c.what + ' — ' + c.who + '</a>';
  }).join(' · ') + '<br>' + D.note_scale;

  buildTravelList();

  function start() {
    if (!initGL()) {
      glBroken = true;
      cv.style.display = 'none';
      photo.style.display = 'block';
      nogl.style.display = 'block';
      nogl.textContent = 'جهازك مش بيدعم العرض ثلاثي الأبعاد — بتشوف صورة ناسا للجسم.';
      renderFacts(byId.sun);
      showFlat(byId.sun);
      return;
    }
    layout();
    tick();
    var q = (location.hash || '').replace('#', '');
    if (q && byId[q]) travelTo(q);
    else renderFacts(byId.sun);
  }

  function boot() {
    if (!stage.clientWidth || !stage.clientHeight) { setTimeout(boot, 50); return; }
    start();
    if ((location.hash || '').replace('#', '') === 'cosmos') showCosmos();
    if ((location.hash || '').replace('#', '') === 'galaxies') showGalaxies();
    if ((location.hash || '').replace('#', '') === 'deepsky') showDeepSky();
    if ((location.hash || '').replace('#', '') === 'sims') showSims();
    var gm = (location.hash || '').match(/^#gal=(\d+)$/);
    if (gm) { showGalaxies(); travelToGalaxy(parseInt(gm[1], 10)); }
    var sm = (location.hash || '').match(/^#star=(\d+)$/);
    if (sm) { showCosmos(); travelToStar(parseInt(sm[1], 10)); }
  }
  /* ===== 2.7 — قناة LampBook جوه التطبيق =====
     مصدر البيانات: feed.json من ريبو lampbook-feed (بيتحدّث من GitHub Action كل ٣٠ دقيقة)،
     ونسخة مدمجة في js/feed.js عشان التطبيق يشتغل من غير نت. */
  var FEED_URL = 'feed-live.json';   // بيجي من ملف بيحدّثه كود أندرويد — الـWebView مش بيدخل النت غير ليوتيوب
  var FEED = null, curVid = null, feedTried = false;

  function el(id) { return document.getElementById(id); }
  function esc(s) {
    return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
  function safeThumb(v) {
    var u = (v && v.thumb) || '';
    return /^(https:\/\/i\.ytimg\.com\/vi\/[A-Za-z0-9_-]+\/[a-z0-9]+\.jpg|thumbs\/[A-Za-z0-9_-]{11}\.jpg)$/.test(u) ? u : '';
  }
  function safeLink(u) {
    return /^https:\/\//.test(String(u || '')) ? u : '';
  }
  function videoById(id) {
    if (!FEED) return null;
    for (var i = 0; i < FEED.videos.length; i++) if (FEED.videos[i].id === id) return FEED.videos[i];
    return null;
  }
  function videoForBody(bid) {
    if (!FEED) return null;
    for (var i = 0; i < FEED.videos.length; i++) {
      var v = FEED.videos[i];
      if (v.topic && v.topic.kind === 'body' && v.topic.id === bid) return v;
    }
    return null;
  }
  function relTime(iso) {
    var t = Date.parse(iso);
    if (!t) return '';
    var mins = Math.round((Date.now() - t) / 60000);
    if (mins < 1) return 'الآن';
    if (mins < 60) return 'قبل ' + ar(mins) + ' دقيقة';
    var hrs = Math.round(mins / 60);
    if (hrs < 24) return 'قبل ' + ar(hrs) + ' ساعة';
    var days = Math.round(hrs / 24);
    if (days === 1) return 'امبارح';
    if (days < 30) return 'قبل ' + ar(days) + ' يوم';
    var d = new Date(t);
    return ar(d.getDate()) + '/' + ar(d.getMonth() + 1) + '/' + ar(d.getFullYear());
  }
  function sourceName(v) {
    var s = v && v.source;
    if (!s) return 'المصدر في الوصف';
    if (s.name) return s.name;
    if (s.url) { var m = /^https?:\/\/([^\/]+)/.exec(s.url); return m ? m[1].replace(/^www\./, '') : s.url; }
    return 'المصدر في الوصف';
  }
  function chipHtml(v) {
    var t = v && v.topic;
    if (!t) return '<span class="chv-chip off">فيديو عام</span>';
    return '<span class="chv-chip">' + esc(t.label) + '</span>';
  }
  function newer(a, b) {
    if (!a || !a.videos || !a.videos.length) return b;
    if (!b || !b.videos || !b.videos.length) return a;
    return (Date.parse(a.updated) || 0) >= (Date.parse(b.updated) || 0) ? a : b;
  }

  /* مصدر حيّ تاني من غير أي مفتاح: rss2json بيحوّل RSS يوتيوب لـJSON وبيبعت CORS.
     بيشتغل من غير cron، وfeed.json يفضل fallback. */
  var CH_ID = 'UCy_z3vKMnY2cr0rd94JVSKw';
  var LIVE_URL = 'https://api.rss2json.com/v1/api.json?count=50&rss_url=' +
    encodeURIComponent('https://www.youtube.com/feeds/videos.xml?channel_id=' + CH_ID);

  function norm(s) {
    return String(s || '').toLowerCase().replace(/(^|[\s،.:؛\-])ال/g, '$1');
  }
  function pickTopic(title, desc) {
    var rules = (window.LBTOPICS || {}).rules || [], i, k, kws;
    var t = norm(title), d = norm(desc), AR = /[\u0600-\u06FF]/;
    for (i = 0; i < rules.length; i++) {
      kws = rules[i].kw.map(norm);
      for (k = 0; k < kws.length; k++) if (t.indexOf(kws[k]) >= 0) return rules[i].topic;
    }
    // مفيش تخمين من الوصف: الوصف بيزقّ موضوع مش بتاع الفيديو (شفق المريخ طلع «نافورة الحمم»).
    // لو العنوان مش واضح، موضوع عام أصدق من موضوع غلط.
    return 'الفضاء';
  }
  function stripHtml(s) {
    return String(s || '').replace(/<br\s*\/?>/gi, '\n').replace(/<[^>]+>/g, '');
  }
  function sourceOf(html) {
    var text = stripHtml(html);
    var lines = text.split('\n').map(function (l) { return l.trim(); }).filter(Boolean);
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i], low = line.toLowerCase();
      if (line.indexOf('المصدر') >= 0 || line.indexOf('المصادر') >= 0 || low.indexOf('source') === 0) {
        var m = /https?:\/\/[^\s»«)\]]+/.exec(line), url = m ? m[0].replace(/[.,;،؛]+$/, '') : null;
        if (!url) {
          for (var j = i + 1; j < Math.min(i + 3, lines.length); j++) {
            var m2 = /https?:\/\/[^\s»«)\]]+/.exec(lines[j]);
            if (m2) { url = m2[0].replace(/[.,;،؛]+$/, ''); break; }
          }
        }
        var name = line.replace(/https?:\/\/[^\s]+/g, '')
          .replace(/^(المصدر|المصادر|Sources?|Source)\s*[:\-–]?\s*/i, '')
          .trim().replace(/[.:،\-–—|]+$/, '');
        if (name.length > 45) name = null;
        if (name && !/[A-Za-z]|ناسا|إيسا|ايسا|وكالة|مرصد|جامعة|مهمة|معهد|مركز/.test(name)) name = null;
        if (!url) {
          var m3 = /\b((?:[a-z0-9-]+\.)+(?:gov|com|org|net|edu|int|mil|eg|ca|uk|de|fr|jp|au))(\/[^\s]*)?/i.exec(line);
          if (m3) url = 'https://' + m3[0].replace(/[.,;،؛]+$/, '');
        }
        if (url || name) return { name: name || null, url: url || null };
      }
    }
    var m4 = /https?:\/\/[^\s»«)\]]+/.exec(text);
    return m4 ? { name: null, url: m4[0].replace(/[.,;،؛]+$/, '') } : null;
  }
  function fromLive(j) {
    if (!j || j.status !== 'ok' || !j.items || !j.items.length) return null;
    var vids = [], i;
    for (i = 0; i < j.items.length; i++) {
      var it = j.items[i];
      var m = /(?:watch\?v=|\/shorts\/|youtu\.be\/)([A-Za-z0-9_-]{6,})/.exec(it.link || it.guid || '');
      if (!m) continue;
      var id = m[1], desc = stripHtml(it.description || '').trim();
      var iso = String(it.pubDate || '').replace(' ', 'T');
      if (!/Z$|[+-]\d\d:?\d\d$/.test(iso)) iso += 'Z';
      vids.push({
        id: id, title: it.title || '', published: iso,
        url: 'https://www.youtube.com/watch?v=' + id,
        thumb: 'thumbs/' + id + '.jpg',
        summary: desc.replace(/\s+/g, ' ').slice(0, 220), desc: desc,
        source: sourceOf(it.description), topic: pickTopic(it.title, desc)
      });
    }
    if (!vids.length) return null;
    vids.sort(function (a, b) { return a.published < b.published ? 1 : -1; });
    return {
      channel: { id: CH_ID, name: 'LampBook', url: 'https://www.youtube.com/@LampBookOfficial' },
      updated: new Date().toISOString(), count: vids.length, videos: vids
    };
  }
  function newestTs(f) {
    if (!f || !f.videos || !f.videos.length) return 0;
    return Date.parse(f.videos[0].published) || 0;
  }

  // فيديوهات مجدولة للمستقبل (premiere) بتيجي في الـfeed بتاريخ لقدام. عرضها كأنها منشورة
  // بيدي المستخدم لينك لفيديو لسه مطلعش. بنشيل اللي تاريخه في المستقبل لحد ما ييجي وقته.
  function publishedOnly(f) {
    if (!f || !f.videos) return f;
    var now = Date.now();
    f.videos = f.videos.filter(function (v) {
      var t = Date.parse(v.published || '');
      return !t || t <= now;
    });
    f.count = f.videos.length;
    return f;
  }

  function consider(f, isLive) {
    if (!f || !f.videos || !f.videos.length) return;
    f = publishedOnly(f);
    if (!f.videos.length) return;
    if (FEED && isLive && newestTs(f) <= newestTs(FEED)) return;  // live only wins when it really is newer
    if (FEED && !isLive && newer(f, FEED) !== f) return;
    FEED = f;
    try { localStorage.setItem('lbfeed', JSON.stringify(f)); } catch (e) { __lbErr('c17', e);}
    renderChannel(); linkBodies();
    // الفيد بيوصل من النت بعد ما الكنوز اتحمّلت: من غير ده كنز فيديو جديد يفضل مخفي لحد ما التطبيق يتقفل ويتفتح
    try { if (window.LBTREASURES) { renderCab(); syncBeacons(); } } catch (e) { __lbErr('c18', e);}
  }

  function renderChannel() {
    if (!FEED || !FEED.videos.length) return;
    var vs = FEED.videos, hero = vs[0];
    var cbSub = el('chb-sub'), cSub = el('chv-sub');
    if (cbSub) cbSub.textContent = hero.title.length > 26 ? hero.title.slice(0, 26) + '…' : hero.title;
    if (cSub) cSub.textContent = ar(vs.length) + ' فيديو · اتحدّث ' + relTime(FEED.updated);
    var body = el('chv-body');
    if (!body) return;
    var h = '';
    var ht = safeThumb(hero);
    h += '<button class="chv-hero" data-vid="' + esc(hero.id) + '">';
    h += '<span class="chv-hth"' + (ht ? ' style="background-image:url(&quot;' + esc(ht) + '&quot;)"' : '') + '>' +
      (ht ? '<img src="' + esc(ht) + '" alt="">' : '') +
      '<span class="chv-grad"></span><span class="chv-badge">جديد</span><span class="chv-bigplay">▶</span></span>';
    h += '<span class="chv-htx"><b>' + esc(hero.title) + '</b><span class="chv-hm">' + chipHtml(hero) +
      '<em>' + esc(sourceName(hero)) + '</em><em>' + relTime(hero.published) + '</em></span></span></button>';
    h += '<div class="chv-sec"><span>كل الفيديوهات</span><i>' + ar(vs.length) + '</i></div><div class="chv-grid">';
    for (var i = 1; i < vs.length; i++) {
      var v = vs[i], t = safeThumb(v);
      h += '<button class="chv-card" data-vid="' + esc(v.id) + '" style="animation-delay:' + Math.min(i * 35, 350) + 'ms">';
      h += '<span class="chv-th"' + (t ? ' style="background-image:url(&quot;' + esc(t) + '&quot;)"' : '') + '>' +
        '<i class="chv-pl">▶</i></span>';
      h += '<span class="chv-ct">' + esc(v.title) + '</span>' +
           (v.embed === false ? '<span class="chv-yt">على يوتيوب بس</span>' : '');
      h += '<span class="chv-cm">' + chipHtml(v) + '<em>' + relTime(v.published) + '</em></span>';
      h += '</button>';
    }
    h += '</div>';
    body.innerHTML = h;
    var btn = el('chbtn-thumb');
    var hthumb = safeThumb(hero);
    if (btn && hthumb) btn.style.backgroundImage = 'url("' + hthumb + '")';
  }

  function openChannel() {
    if (!FEED) return;
    document.body.classList.remove('vfocus', 'appsopen', 'cabopen', 'treasure');
    document.body.classList.add('chon');
    var tools = el('tools'); if (tools) tools.classList.remove('show');
    renderChannel();
    if (!document.body.classList.contains('simson')) {
      var home = el('home'); if (home && home.onclick) home.onclick();
    }
  }
  function closeChannel() { document.body.classList.remove('chon'); }
  // ملاحظة: openChannel/openVideo/openTreasure تحت لازم يقفلوا appsopen كمان

  function focusTopic(t) {
    if (!t) return;
    var sheet = el('sheet'), i;
    if (t.kind === 'body' && byId[t.id]) {
      travelTo(t.id);
      if (sheet) sheet.classList.remove('open');
    } else if (t.kind === 'deepsky') {
      showDeepSky();
      for (i = 0; i < D.deepsky.length; i++) if (D.deepsky[i].id === t.id) { travelToDeep(i); break; }
    } else if (t.kind === 'galaxy') {
      showGalaxies();
      for (i = 0; i < D.galaxies.length; i++) if (D.galaxies[i].id === t.id) { travelToGalaxy(i); break; }
    } else if (t.kind === 'deepsky-group') {
      showDeepSky();
      var b = el('dg-' + t.id);
      if (b && b.onclick) b.onclick();
    } else if (t.kind === 'missions') {
      showMissions();
    } else if (t.kind === 'solar') {
      showSolar();
    }
  }

  function openVideo(v) {
    if (!v) return;
    // فيديو مجدول (premiere) ممكن يوصل من feed قديم مخزّن. منفتحش صفحة فاضية: نقول إنه لسه ما نزلش.
    var vt = Date.parse(v.published || '');
    if (vt && vt > Date.now()) {
      var fd = new Date(vt);
      toast('الفيديو ده لسه ما نزلش — بينزل ' + ar(fd.getDate()) + '/' + ar(fd.getMonth() + 1) + ' الساعة ' + ar(fd.getHours() % 12 || 12));
      return;
    }
    curVid = v;
    document.body.classList.remove('chon', 'appsopen', 'cabopen', 'treasure');
    document.body.classList.add('vfocus');
    el('vc-title').textContent = v.title;
    el('vc-meta').innerHTML = chipHtml(v) + '<span class="dot">·</span>' + esc(sourceName(v)) +
      '<span class="dot">·</span>' + relTime(v.published);
    var t = safeThumb(v);
    el('vc-thumb').style.backgroundImage = t ? 'url("' + t + '")' : '';
    var src = el('vc-src');
    if (v.source && safeLink(v.source.url)) { src.href = v.source.url; src.style.display = ''; }
    else { src.style.display = 'none'; }
    var fb = el('vc-facts');
    var kd = v.topic && v.topic.kind;
    fb.style.display = v.topic ? '' : 'none';
    fb.textContent = kd === 'body' ? 'تفاصيل الجسم'
      : kd === 'galaxy' ? 'شوف المجرّة'
      : kd === 'solar' ? 'النظام الشمسي'
      : kd === 'missions' ? 'المهمّات'
      : 'شوف المكان';
    focusTopic(v.topic);
    try { localStorage.setItem('lbseen', v.id); } catch (e) { __lbErr('c19', e);}
    var dot = el('chb-dot'); if (dot) dot.style.display = 'none';
  }
  function closeVideo() { document.body.classList.remove('vfocus'); openChannel(); }

  // المشغّل جوه الـWebView ممكن يفضل إطار أسود (يوتيوب مش بيشتغل جوه التطبيق على ناس كتير).
  // فمفيش سكوت: الزرار فوق الإطار من أول لحظة، ولو مفيش تشغيل في ٤ ثواني البانل بياخد مكان الإطار.
  var plTimer = null, plAlive = false;
  function plAliveNow() {
    plAlive = true;
    document.body.classList.remove('plfail');
  }
  window.addEventListener('message', function (e) {
    var o = String(e.origin || '');
    if (o.indexOf('youtube.com') < 0 && o.indexOf('youtube-nocookie.com') < 0) return;
    var d = e.data;
    if (typeof d === 'string') { try { d = JSON.parse(d); } catch (err) { __lbErr('c20', err); return; } }
    if (!d || !d.event) return;
    // info 1 = بيشتغل، 3 = بيحمّل؛ الاتنين معناهم إن المشغّل عايش وبيحاول يشغّل
    if (d.event === 'onStateChange' && (d.info === 1 || d.info === 3)) plAliveNow();
    // 101/150 = صاحب الفيديو قافل الإنبد. ده مش عيب شبكة، ده الفيديو نفسه.
    if (d.event === 'onError' || (d.event === 'infoDelivery' && d.info && d.info.errorCode)) {
      var code = (d.info && d.info.errorCode) || d.info;
      __lbLog('PLAYERERR ' + code);
      plAlive = false;
      document.body.classList.remove('pllive');
      document.body.classList.add('plfail');
    }
  });
  function playVideo(v) {
    if (!v) return;
    // الفيديو اللي مش قابل للإنبد (من جدول يوتيوب) ما بيفتحش مشغّل أصلاً
    if (v.embed === false) {
      el('pl-title').textContent = v.title || '';
      el('pl-ext').href = v.url || ('https://www.youtube.com/watch?v=' + v.id);
      document.body.classList.remove('pllive');
      document.body.classList.add('plon', 'plfail');
      return;
    }
    var at = null, mt = /[?&]t=(\d+)/.exec(String(v.url || ''));
    if (mt) at = mt[1];
    el('pl-frame').src = 'about:blank';
    el('pl-title').textContent = v.title;
    el('pl-ext').href = v.url;
    var t = safeThumb(v);
    var po = el('pl-poster');
    if (po) po.style.backgroundImage = t ? 'url("' + t + '")' : 'none';
    document.body.classList.remove('plfail');
    document.body.classList.remove('pllive');
    document.body.classList.add('plon');
    var pb = el('pl-play');
    if (pb) pb.onclick = function () {
      var fr = el('pl-frame');
      // معيار النجاح بقى «الإنبد حمّل صفحته» (حدث load على الـiframe)، مش «وصلت رسالة onReady».
      // يوتيوب مش مضمون يبعت onReady، فالحكم القديم كان بيعلّم مشغّل شغال على إنه فاشل.
      plAlive = false;
      document.body.classList.remove('plfail');
      fr.onload = function () {
        plAlive = true;
        document.body.classList.remove('plfail');
        document.body.classList.add('pllive');
      };
      fr.src = 'https://www.youtube.com/embed/' + encodeURIComponent(v.id) +
        '?autoplay=1&rel=0&playsinline=1&modestbranding=1&enablejsapi=1&origin=https%3A%2F%2Fappassets.androidplatform.net' +
        (at ? ('&start=' + at) : '');
      document.body.classList.add('pllive');
      if (plTimer) clearTimeout(plTimer);
      // ١٥ ثانية مش ٤: الإنبد على شبكة بطيئة بياخد وقت، والحكم بدري كان بيغلط
      plTimer = setTimeout(function () {
        if (!plAlive && document.body.classList.contains('plon')) document.body.classList.add('plfail');
      }, 15000);
    };
  }
  function closePlayer() {
    if (plTimer) clearTimeout(plTimer);
    document.body.classList.remove('plfail');
    document.body.classList.remove('pllive');
    el('pl-frame').src = 'about:blank';
    document.body.classList.remove('plon');
  }

  function lbBodyVideo(b) {
    var box = el('bvideo');
    if (!box) return;
    var v = b ? videoForBody(b.id) : null;
    if (!v) { box.hidden = true; box.innerHTML = ''; return; }
    var t = safeThumb(v);
    box.hidden = false;
    box.innerHTML = '<button class="bv" data-bvid="' + esc(v.id) + '">' +
      '<span class="bv-th"' + (t ? ' style="background-image:url(&quot;' + esc(t) + '&quot;)"' : '') + '><i>▶</i></span>' +
      '<span class="bv-tx"><b>' + esc(v.title) + '</b><span>' + chipHtml(v) + ' · ' + esc(sourceName(v)) +
      '</span></span></button>';
  }
  window.lbBodyVideo = lbBodyVideo;

  function loadFeed() {
    if (feedTried) return;
    feedTried = true;
    var cached = null;
    try { cached = JSON.parse(localStorage.getItem('lbfeed') || 'null'); } catch (e) { __lbErr('c21', e);}
    FEED = publishedOnly(newer(window.LBFEED || null, cached));
    if (FEED) { renderChannel(); linkBodies(); }
    if (!window.fetch) return;
    fetch(FEED_URL + '?t=' + Date.now(), { cache: 'no-store' })
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (f) { consider(f, false); })
      .catch(function () {});
    fetch(LIVE_URL)
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (j) { consider(fromLive(j), true); })
      .catch(function () {});
  }
  function linkBodies() {
    if (!FEED) return;
    BODIES.forEach(function (b) {
      var v = videoForBody(b.id);
      if (v) b.video = v.url;
    });
    var dot = el('chb-dot'), seen = null;
    try { seen = localStorage.getItem('lbseen'); } catch (e) { __lbErr('c22', e);}
    if (dot && FEED.videos[0] && FEED.videos[0].id !== seen) dot.style.display = '';
  }

  var btnCh = el('chbtn');
  if (btnCh) btnCh.onclick = openChannel;
  var btnChClose = el('chv-close');
  if (btnChClose) btnChClose.onclick = closeChannel;
  var bodyCh = el('chv-body');
  if (bodyCh) bodyCh.addEventListener('click', function (e) {
    var b = e.target && e.target.closest ? e.target.closest('[data-vid]') : null;
    if (b) { sfx(660, 0.09); openVideo(videoById(b.getAttribute('data-vid'))); }
  });
  var vcClose = el('vc-close'); if (vcClose) vcClose.onclick = closeVideo;
  var vcPlay = el('vc-play'); if (vcPlay) vcPlay.onclick = function () { playVideo(curVid); };
  var vcThumb = el('vc-thumb'); if (vcThumb) vcThumb.onclick = function () { playVideo(curVid); };
  var vcFacts = el('vc-facts');
  if (vcFacts) vcFacts.onclick = function () {
    document.body.classList.remove('vfocus');
    var sheet = el('sheet');
    if (sheet) sheet.classList.add('open');
    if (curVid && curVid.topic && curVid.topic.kind === 'body') travelTo(curVid.topic.id);
  };
  var plClose = el('pl-close'); if (plClose) plClose.onclick = closePlayer;
  var bvideo = el('bvideo');
  if (bvideo) bvideo.addEventListener('click', function (e) {
    var b = e.target && e.target.closest ? e.target.closest('[data-bvid]') : null;
    if (b) playVideo(videoById(b.getAttribute('data-bvid')));
  });
  if (video) video.addEventListener('click', function (e) {
    var m = /(?:watch\?v=|youtu\.be\/)([A-Za-z0-9_-]{6,})/.exec(video.href || '');
    if (m && videoById(m[1])) { e.preventDefault(); playVideo(videoById(m[1])); }
  });
  var tabsEl = el('tabs');
  if (tabsEl) tabsEl.addEventListener('click', function () { closeChannel(); });
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape') { closePlayer(); closeChannel(); }
  });

  loadFeed();
  (function () {
    var hash = location.hash || '';
    var w = /#watch=([A-Za-z0-9_-]+)/.exec(hash);
    if (w) { setTimeout(function () { var v = videoById(w[1]); if (v) openVideo(v); }, 500); }
    else if (/#channel/.test(hash)) setTimeout(openChannel, 400);
  })();

  /* ===== 2.8 — الكنوز والإنجازات =====
     كل حاجة اتكلمنا عنها في فيديو بتتحط في مكانها الحقيقي على الجسم.
     البيانات من treasures.json في ريبو lampbook-feed، والنسخة المدمجة js/treasures.js أوفلاين. */
  var TRE = null, achState = {}, curTre = null, beacons = [], pinEl = null, pinTre = null;
  var TRE_URL = 'https://raw.githubusercontent.com/omegalampo7-ops/lampbook-feed/main/treasures.json';

  function tEl(id) { return document.getElementById(id); }
  function loadAch() { try { achState = JSON.parse(localStorage.getItem('lbach') || '{}') || {}; } catch (e) { __lbErr('c23', e); achState = {}; } }
  function saveAch() { try { localStorage.setItem('lbach', JSON.stringify(achState)); } catch (e) { __lbErr('c24', e);} }
  function achCount() { var n = 0; for (var k in achState) if (achState[k]) n++; return n; }

  // أيقونة لكل نوع كنز — الشمعة تفضل للشمعة بس
  var TICON = {
    candle: '\uD83D\uDD6F', ice: '\u2744', wave: '\u2248', drop: '\u25CD',
    volcano: '\u25B2', glacier: '\u2744', crater: '\u25CE', storm: '\u273A',
    aurora: '\u2726', mountain: '\u26F0', fish: '\uD83D\uDC1F', sun: '\u2600',
    hole: '\u273A'
  };
  function treIcon(t) { return (t && TICON[t.icon]) || '\u2726'; }

  // كنز بيظهر بس لو ليه فيديو منشور فعلاً على القناة (مش مجرد id في البيانات)
  function treVisible(t) {
    if (!t || !t.videoId) return false;
    // كنز الموديل ما يظهرش في نسخة قديمة من التطبيق مفيهاش كود الموديل
    if (t.model && !window['open_' + t.model]) return false;
    // الإنجاز اللي المستخدم خده ما يختفيش لو الفيديو خرج من آخر ١٥ فيديو في الفيد
    if (t.achievement && achState && achState[t.achievement.id]) return true;
    return !!videoById(t.videoId);
  }
  function visibleTreasures() {
    var out = [];
    if (!TRE || !TRE.treasures) return out;
    for (var i = 0; i < TRE.treasures.length; i++) if (treVisible(TRE.treasures[i])) out.push(TRE.treasures[i]);
    return out;
  }

  function latLon(r, lat, lon) {
    var phi = (90 - lat) * Math.PI / 180, th = lon * Math.PI / 180;
    return new THREE.Vector3(r * Math.sin(phi) * Math.cos(th), r * Math.cos(phi), r * Math.sin(phi) * Math.sin(th));
  }

  var softTex = null;
  function softGlow() {
    if (softTex) return softTex;
    var c = document.createElement('canvas'); c.width = c.height = 96;
    var x = c.getContext('2d');
    var g = x.createRadialGradient(48, 48, 1, 48, 48, 47);
    g.addColorStop(0, 'rgba(255,255,255,1)');
    g.addColorStop(0.35, 'rgba(255,226,170,.55)');
    g.addColorStop(1, 'rgba(255,200,110,0)');
    x.fillStyle = g; x.fillRect(0, 0, 96, 96);
    softTex = new THREE.CanvasTexture(c);
    return softTex;
  }

  var ICOL = { candle: 0xffd27a, ice: 0x9fd8ff, wave: 0x4fa8d8, drop: 0x6fc0e0, volcano: 0xff7a3c,
    glacier: 0xbfe4ff, crater: 0xd8d0c0, storm: 0xe2a05a, aurora: 0x7ff0c0, mountain: 0xd8c9a8,
    fish: 0x7fd8d0, sun: 0xffd27a };
  function makeCandle(r, ic) {
    var g = new THREE.Group();
    if (ic && ic !== 'candle') {           // مش شمعة: هالة بلون الأيقونة بس، من غير شمع
      var gl2 = new THREE.Sprite(new THREE.SpriteMaterial({
        map: softGlow(), color: ICOL[ic] || 0xffd27a, transparent: true, opacity: 0.85,
        depthWrite: false, blending: THREE.AdditiveBlending
      }));
      gl2.scale.set(r * 0.045, r * 0.045, 1);
      g.add(gl2);
      g.userData.glow = gl2;
      return g;
    }
    var h = r * 0.05;
    var wax = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.012, r * 0.014, h, 12),
      new THREE.MeshStandardMaterial({ color: 0xf3e6c8, roughness: 0.9, emissive: 0x2a2216 }));
    wax.position.y = h / 2;
    g.add(wax);
    var flame = new THREE.Sprite(new THREE.SpriteMaterial({
      map: softGlow(), color: 0xffb347, transparent: true, opacity: 0.95,
      depthWrite: false, blending: THREE.AdditiveBlending
    }));
    flame.scale.set(r * 0.02, r * 0.02, 1);
    flame.position.y = h * 1.06;
    g.add(flame);
    var glow = new THREE.Sprite(new THREE.SpriteMaterial({
      map: softGlow(), color: 0xffd27a, transparent: true, opacity: 0.55,
      depthWrite: false, blending: THREE.AdditiveBlending
    }));
    glow.scale.set(r * 0.05, r * 0.05, 1);
    glow.position.y = h * 0.92;
    g.add(glow);
    g.userData.flame = flame; g.userData.glow = glow;
    return g;
  }

  function syncBeacons() {
    if (!TRE || !TRE.treasures) return;
    visibleTreasures().forEach(function (t) {
      if (!t.body) return;                 // كنز موديل مستقل: مش على جسم
      var pv = pivots[t.body], b = byId[t.body];
      if (!pv || !b) return;
      var mesh = null;
      for (var i = 0; i < pv.children.length; i++) if (pv.children[i].isMesh) { mesh = pv.children[i]; break; }
      if (!mesh) return;
      for (var k = 0; k < beacons.length; k++) if (beacons[k].id === t.id && beacons[k].mesh === mesh) return;
      var r = bodyRadius(b);
      var g = makeCandle(r, t.icon);
      g.userData.treasure = t.id;
      var p = latLon(r * 1.01, t.lat, t.lon);
      g.position.copy(p);
      mesh.add(g);
      beacons.push({ id: t.id, group: g, mesh: mesh, body: t.body, r: r });
    });
  }

  function worldOf(bc) {
    var v = new THREE.Vector3();
    bc.group.getWorldPosition(v);
    return v;
  }

  var tLight = null;
  function fillLight() {
    if (tLight) return tLight;
    if (!scene) return null;
    tLight = new THREE.PointLight(0xffffff, 0, 0, 2);
    scene.add(tLight);
    return tLight;
  }

  function tickTreasure() {
    requestAnimationFrame(tickTreasure);
    if (window.__lbMapOpen) return;
    if (!TRE) return;
    if (!beacons.length) syncBeacons();
    if (!pinEl) return;
    // كشاف خفيف من ناحية المشاهد وقت فتح كنز، عشان الجسم ما يبقاش أسود
    var fl = fillLight();
    var tOpen = document.body.classList.contains('treasure');
    if (fl) {
      fl.intensity = tOpen ? 0.14 : 0;
      if (tOpen) { fl.position.copy(camera.position); fl.distance = Math.max(1e-4, camR * 1.5); }
    }

    var bc = null, i;
    for (i = 0; i < beacons.length; i++) if (beacons[i].body === focusId) { bc = beacons[i]; break; }
    if (!bc) { pinEl.style.display = 'none'; pinTre = null; return; }
    var wp = worldOf(bc);
    var dist = camera.position.distanceTo(wp);
    var t = null;
    for (i = 0; i < TRE.treasures.length; i++) if (TRE.treasures[i].id === bc.id) t = TRE.treasures[i];
    if (dist > bc.r * 26) { pinEl.style.display = 'none'; pinTre = null; return; }
    var v = wp.clone().project(camera);
    if (v.z > 1 || v.z < -1) { pinEl.style.display = 'none'; pinTre = null; return; }
    var w = stage.clientWidth, h = stage.clientHeight;
    pinEl.style.display = 'flex';
    var px = (v.x * 0.5 + 0.5) * w, py = (-v.y * 0.5 + 0.5) * h;
    // خلّي العلامة جوه قرص الكوكب على الشاشة، وبعدين جوه حدود المسرح
    var bw = worldPos(focusId);
    var dcam = Math.max(1e-6, camera.position.distanceTo(bw));
    var vfov = camera.fov * Math.PI / 180;
    var discR = (bc.r / (dcam * Math.tan(vfov / 2))) * (h / 2);
    var ctr = bw.clone().project(camera);
    var ccx = (ctr.x * 0.5 + 0.5) * w, ccy = (-ctr.y * 0.5 + 0.5) * h;
    var dx = px - ccx, dy = py - ccy, dd = Math.hypot(dx, dy), lim = discR * 0.78;
    if (dd > lim && dd > 0.001) { px = ccx + dx / dd * lim; py = ccy + dy / dd * lim; }
    var lw = pinEl.offsetWidth || 180, lh = pinEl.offsetHeight || 34;
    px = Math.max(lw * 0.55, Math.min(w - lw * 0.55, px));
    py = Math.max(lh * 0.7, Math.min(h - lh * 0.7, py));
    pinEl.style.left = Math.round(px) + 'px';
    pinEl.style.top = Math.round(py) + 'px';
    if (pinTre !== t) {
      pinTre = t;
      tEl('tpin-tx').textContent = t ? t.title : '';
      var ring = pinEl.querySelector('.tpin-ring');
      if (ring) ring.textContent = treIcon(t);
      pinEl.classList.toggle('done', !!(t && achState[t.achievement.id]));
    }
    // حجم العلامة ثابت على الشاشة تقريبًا: بتكبر مع بُعد الكاميرا
    var k2 = Math.max(0.8, Math.min(7, dist / Math.max(1e-9, bc.r)));
    bc.group.scale.setScalar(k2 * 0.5);
  }

  function openTreasure(t) {
    if (!treVisible(t)) return;
    var icEl = document.querySelector('#tcard .tc-ic');
    if (icEl) icEl.textContent = treIcon(t);
    if (!t) return;
    curTre = t;
    var done = !!achState[t.achievement.id];
    tEl('tc-title').textContent = t.title;
    tEl('tc-place').textContent = t.place;
    var q = tEl('tc-quote');
    if (t.quote) { q.textContent = '«' + t.quote + '»'; q.style.display = ''; }
    else { q.textContent = 'الفيديو اللي بيتكلم عنها لسه ما نزلش — أول ما ينزل، جملته بتتحط هنا.'; q.style.display = ''; }
    var claim = tEl('tc-claim');
    claim.textContent = done ? 'الإنجاز معاك ✓' : 'خد الإنجاز';
    claim.classList.toggle('done', done);
    var play = tEl('tc-play');
    // الكارت بيفضل ظاهر لو المستخدم خد الإنجاز، بس الزرار مايظهرش لو الفيديو مش متاح
    var avail = !!(t.videoId && videoById(t.videoId));
    play.style.display = avail ? '' : 'none';
    // الزرار نفسه يقول اللحظة، مش رقم لوحده في سطر خافت
    if (play) play.textContent = (avail && t.t != null) ? ('▶ الفيديو من ' + mmss(t.t)) : '▶ الفيديو';
    var tm = tEl('tc-time');
    if (tm) {
      if (!avail) { tm.textContent = 'الفيديو بينزل قريبًا'; tm.style.display = ''; }
      else if (t.t != null) { tm.textContent = 'اللحظة في الفيديو: ' + mmss(t.t); tm.style.display = ''; }
      else { tm.textContent = 'اللحظة في الفيديو: مش متسجلة'; tm.style.display = ''; }
    }
    var md = tEl('tc-model');
    if (md) {
      if (t.model) { md.style.display = ''; md.onclick = function () { openModelFor(curTre); }; }
      else md.style.display = 'none';
    }
    var src = tEl('tc-src');
    if (t.place_source && /^https:\/\//.test(t.place_source.url)) { src.href = t.place_source.url; src.style.display = ''; }
    else src.style.display = 'none';
    document.body.classList.add('treasure');
    fixStage();
    var bc = null;
    for (var i = 0; i < beacons.length; i++) if (beacons[i].id === t.id) bc = beacons[i];
    if (bc) {
      var wp = worldOf(bc);
      var ctr = worldPos(focusId) || wp;
      if (target) target.copy(ctr);
      // نقف فوق الكنز نفسه: العلامة تبقى في قلب الديسك مش على الحرف
      var dir = wp.clone().sub(ctr);
      var sunDir = new THREE.Vector3(0, 0, 0).sub(ctr);
      if (dir.lengthSq() > 1e-12 && sunDir.lengthSq() > 1e-12) {
        dir.normalize(); sunDir.normalize();
        // نميل شوية ناحية الشمس عشان السطح يبان منوّر
        dir.multiplyScalar(0.62).add(sunDir.multiplyScalar(0.38)).normalize();
        theta = Math.atan2(dir.x, dir.z);
        phi = Math.min(2.5, Math.max(0.35, Math.acos(Math.max(-1, Math.min(1, dir.y)))));
      }
      fly = { t0: performance.now(), dur: 1400, fromR: camR, toR: Math.max(bc.r * 7, 0.0008) };
    }
  }
  function closeTreasure() { document.body.classList.remove('treasure'); fixStage(); }

  function claimTreasure() {
    if (!curTre) return;
    var id = curTre.achievement.id;
    if (achState[id]) return;
    achState[id] = new Date().toISOString();
    saveAch();
    tEl('tc-claim').textContent = 'الإنجاز معاك ✓';
    tEl('tc-claim').classList.add('done');
    toast('إنجاز جديد: ' + curTre.achievement.title);
    renderCab(); updateAchBtn();
    // الإنجاز بيفتح حاجة فعلاً: لو الكنز ليه موديل، الموديل هو المكافأة
    if (curTre.model) setTimeout(function () { openModelFor(curTre); }, 420);
  }

  function toast(msg) {
    var el2 = tEl('toast');
    if (!el2) return;
    el2.textContent = msg;
    el2.classList.add('show');
    clearTimeout(el2._t);
    el2._t = setTimeout(function () { el2.classList.remove('show'); }, 3200);
  }

  function updateAchBtn() {
    var n = tEl('achbtn-n');
    if (n) n.textContent = ar(achCount());
  }

  function renderCab() {
    var box = tEl('cab-body');
    if (!box || !TRE) return;
    var vis = visibleTreasures(), got = 0;
    vis.forEach(function (t) { if (achState[t.achievement.id]) got++; });
    tEl('cab-sub').textContent = 'فتحت ' + ar(got) + ' من ' + ar(vis.length);
    var h = '';
    vis.forEach(function (t) {
      var done = !!achState[t.achievement.id];
      h += '<button class="cab-card' + (done ? ' on' : '') + '" data-tre="' + esc(t.id) + '">';
      h += '<span class="cab-med">' + (done ? treIcon(t) : '\uD83D\uDD12') + '</span>';
      var where = t.where || ('على ' + bodyName(t.body));
      h += '<span class="cab-tx"><b>' + esc(done ? t.achievement.title : (t.model ? ('موديل: ' + t.title) : ('كنز مستخبي ' + where))) + '</b>';
      var sub = done ? t.achievement.desc : (t.riddle || ('فيه حاجة مستنية ' + where + ' — دوّر عليها'));
      h += '<i>' + esc(sub) + '</i></span>';
      h += '</button>';
    });
    box.innerHTML = h;
    updateAchBtn();
  }
  function bodyName(id) { return byId[id] ? byId[id].name : id; }

  // ٩٠ ثانية → ١:٣٠ بأرقام عربية-هندية
  function mmss(sec) {
    // العرض ياخد أرضية الرقم زيّ اللينك بالظبط: 4.5 ثانية تظهر ٠:٠٤ وتفتح على t=4
    var s2 = Math.max(0, Math.floor(sec));
    var m = Math.floor(s2 / 60), r = s2 % 60;
    return ar(m) + ':' + (r < 10 ? '٠' : '') + ar(r);
  }

  function openModelFor(t) {
    if (!t || !t.model) return;
    var f = window['open_' + t.model];
    if (f) f(t);
  }

  function openCab() {
    if (!TRE) return;
    renderCab();
    document.body.classList.remove('chon', 'vfocus', 'treasure', 'appsopen');
    document.body.classList.add('cabopen');
  }
  function closeCab() { document.body.classList.remove('cabopen'); }

  function loadTreasures() {
    TRE = window.LBTREASURES || null;
    loadAch();
    if (TRE) { renderCab(); syncBeacons(); }
    if (!window.fetch) return;
    fetch(TRE_URL + '?t=' + Date.now(), { cache: 'no-store' })
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (j) {
        if (!j || !j.treasures || !j.treasures.length) return;
        TRE = j; beacons = []; renderCab(); syncBeacons();
      })
      .catch(function () {});
  }

  // المسرح بيتغيّر مقاسه لما الكارت أو الخزانة يفتحوا — من غير ده الكوكب بيتمدّد
  if (window.ResizeObserver && stage) {
    try { new ResizeObserver(function () { resize(); }).observe(stage); } catch (e) { __lbErr('c25', e);}
  }
  function fixStage() { setTimeout(function () { try { resize(); } catch (e) { __lbErr('c26', e);} }, 80); setTimeout(function () { try { resize(); } catch (e) { __lbErr('c27', e);} }, 320); }

  pinEl = tEl('tpin');
  if (pinEl) pinEl.addEventListener('click', function () { if (pinTre) { sfx(700, 0.1); openTreasure(pinTre); } });
  var tcClose = tEl('tc-close'); if (tcClose) tcClose.onclick = closeTreasure;
  var tcClaim = tEl('tc-claim'); if (tcClaim) tcClaim.onclick = claimTreasure;
  var tcPlay = tEl('tc-play');
  if (tcPlay) tcPlay.onclick = function () {
    if (!curTre || !curTre.videoId) return;
    var v = videoById(curTre.videoId);
    if (!v) { toast('الفيديو بينزل قريبًا'); return; }
    if (v) { var vv2 = {}; for (var k2 in v) vv2[k2] = v[k2];
      vv2.url = 'https://www.youtube.com/watch?v=' + curTre.videoId + (curTre.t != null ? ('&t=' + Math.floor(curTre.t)) : '');
      playVideo(vv2); }
    else playVideo({ id: curTre.videoId, title: curTre.title, url: 'https://www.youtube.com/watch?v=' + curTre.videoId });
  };
  var achBtn = tEl('achbtn'); if (achBtn) achBtn.onclick = openCab;
  var cabClose = tEl('cab-close'); if (cabClose) cabClose.onclick = closeCab;
  var cabBody = tEl('cab-body');
  if (cabBody) cabBody.addEventListener('click', function (e) {
    var b = e.target && e.target.closest ? e.target.closest('[data-tre]') : null;
    if (!b) return;
    var id = b.getAttribute('data-tre');
    for (var i = 0; i < (TRE ? TRE.treasures.length : 0); i++) {
      if (TRE.treasures[i].id !== id) continue;
      var tt = TRE.treasures[i];
      closeCab();
      if (tt.model) { openTreasure(tt); setTimeout(function () { openModelFor(tt); }, 260); }
      else { travelTo(tt.body); setTimeout(function () { openTreasure(tt); }, 900); }
    }
  });

  window.LBTR = {
    setCur: function (t) { curTre = t; },
    claim: claimTreasure,
    ach: function () { return achState; },
    renderCab: renderCab,
    open: openTreasure,
    play: function (id, at) {
      if (!id) return;
      var v = videoById(id);
      var base = 'https://www.youtube.com/watch?v=' + id + (at != null ? ('&t=' + Math.floor(at)) : '');
      if (v) { var vv = {}; for (var k in v) vv[k] = v[k]; vv.url = base; playVideo(vv); }
      else playVideo({ id: id, title: 'LampBook', url: base });
    }
  };

  loadTreasures();
  updateAchBtn();
  tickTreasure();
  (function () {
    if (/#ach/.test(location.hash || '')) setTimeout(openCab, 700);
    var m = /#treasure=([A-Za-z0-9_-]+)/.exec(location.hash || '');
    if (m) setTimeout(function () {
      for (var i = 0; i < (TRE ? TRE.treasures.length : 0); i++) {
        if (TRE.treasures[i].id === m[1]) { travelTo(TRE.treasures[i].body); openTreasure(TRE.treasures[i]); }
      }
    }, 900);
  })();

  /* ===== 2.8 — خانة تطبيقاتنا ===== */
  var APPS = null;
  var APPS_URL = 'https://raw.githubusercontent.com/omegalampo7-ops/lampbook-feed/main/apps.json';

  function renderApps() {
    var box = tEl('apps-body');
    if (!box || !APPS) return;
    var h = '';
    APPS.apps.forEach(function (a) {
      var u = /^https:\/\//.test(a.url || '') ? a.url : '#';
      h += '<a class="cab-card app" href="' + esc(u) + '" target="_blank" rel="noopener">';
      h += '<span class="cab-med on">' + esc(a.icon || '📦') + '</span>';
      h += '<span class="cab-tx"><b>' + esc(a.name) + '</b><i>' + esc(a.line || '') + '</i></span>';
      h += '<span class="app-tag">' + esc(a.tag || '') + '</span></a>';
    });
    box.innerHTML = h;
  }
  function openApps() {
    if (!APPS) return;
    renderApps();
    document.body.classList.remove('chon', 'vfocus', 'treasure', 'cabopen', 'appsopen');
    document.body.classList.add('appsopen');
  }
  function closeApps() { document.body.classList.remove('appsopen'); }

  APPS = window.LBAPPS || null;
  if (APPS) renderApps();
  if (window.fetch) {
    fetch(APPS_URL + '?t=' + Date.now(), { cache: 'no-store' })
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (j) { if (j && j.apps && j.apps.length) { APPS = j; renderApps(); } })
      .catch(function () {});
  }
  var appsBtn = tEl('appsbtn');
  if (appsBtn) appsBtn.onclick = function () { var t = tEl('tools'); if (t) t.classList.remove('show'); openApps(); };
  var appsClose = tEl('apps-close');
  if (appsClose) appsClose.onclick = closeApps;
  if (/#apps/.test(location.hash || '')) setTimeout(openApps, 600);

  if (document.readyState === 'complete') boot();
  else window.addEventListener('load', boot);
  // 2.9 — رجوع من وضع السطح: الكاميرا تبعد شوية عن الجسم
  // زر الرجوع بتاع أندرويد: يقفل الشاشة المفتوحة الأول بدل ما يطلّع المستخدم من التطبيق.
  // بيرجّع 1 لو handled، و0 لو مفيش حاجة مفتوحة (ساعتها أندرويد بيعمل اللي هو عايزه).
  window.lbBack = function () {
    try {
      var b = document.body;
      if (b.classList.contains('vfocus')) { closeVideo(); return 1; }
      if (b.classList.contains('chon')) { closeChannel(); return 1; }
      if (b.classList.contains('cabopen')) { closeCab(); return 1; }
      if (b.classList.contains('appsopen')) { closeApps(); return 1; }
      if (b.classList.contains('treasure')) { closeTreasure(); return 1; }
      if (travelList && travelList.style.display === 'block') { hideTravel(); return 1; }
      if (b.classList.contains('simson')) { showSolar(); return 1; }
      if (mode === 'cosmos' || mode === 'galaxies' || mode === 'deepsky') { showSolar(); return 1; }
      if (focusId && focusId !== 'sun') { travelHome(); return 1; }
    } catch (e) { __lbErr('c30', e); }
    return 0;
  };
  window.lbSurfExit = function () {
    var b = byId[focusId];
    if (b && b.radius_km) camRTarget = Math.max(0.12, bodyRadius(b) * 4.2);
    userZoomed = false;
  };
  // ===== TEST DRIVER (#test) — بيشتغل بس لما الـhash يبقى #test =====
  var __lbT = { on: /(^|#)test/.test(location.hash || ''), errs: [] };
  var __lbStackN = 0;
  window.addEventListener('error', function (e) {
    var msg = 'ONERROR ' + (e.message || '') + ' @' + String(e.filename || '').split('/').pop() + ':' + e.lineno;
    if (__lbStackN < 3) {
      __lbStackN++;
      var st = '';
      try { st = String((e.error && e.error.stack) || '').replace(/\n/g, ' << ').slice(0, 420); } catch (x) {}
      msg += ' STACK[' + __lbStackN + '] ' + st;
    }
    __lbT.errs.push(msg);
  });
  window.addEventListener('unhandledrejection', function (e) {
    __lbT.errs.push('REJECT ' + ((e.reason && e.reason.message) || e.reason));
  });
  function __lbLog(s) { try { console.log('LBTEST ' + s); } catch (e) {} }

  function __lbTextAudit(tag) {
    var bad = [], i, els = document.body.querySelectorAll('*'), n = 0;
    for (i = 0; i < els.length; i++) {
      var el = els[i];
      if (el.children.length) continue;
      if (el.offsetParent === null && el.id !== 'gl') continue;
      var t = (el.textContent || '').trim();
      if (!t) continue;
      n++;
      if (/undefined|NaN|\[object|Infinity|Infinit/.test(t)) bad.push((el.id || el.tagName) + '=' + t.slice(0, 32));
    }
    __lbLog('TEXTAUDIT ' + tag + ' leaves=' + n + ' bad=' + bad.length + (bad.length ? ' :: ' + bad.slice(0, 8).join(' | ') : ''));
  }

  function __lbClipAudit(tag) {
    var cut = [], els = document.body.querySelectorAll('*'), i;
    for (i = 0; i < els.length; i++) {
      var el = els[i];
      if (el.offsetParent === null || el.children.length) continue;
      var t = (el.textContent || '').trim();
      if (!t || t.length < 2) continue;
      if (el.scrollWidth > el.clientWidth + 2 && el.clientWidth > 0)
        cut.push((el.id || el.className || el.tagName) + '(' + el.clientWidth + '<' + el.scrollWidth + ')');
    }
    __lbLog('CLIPAUDIT ' + tag + ' cut=' + cut.length + (cut.length ? ' :: ' + cut.slice(0, 8).join(' | ') : ''));
  }

  var __lbSteps = [];
  function __lbStep(name, fn, dwell) { __lbSteps.push({ name: name, fn: fn, dwell: dwell || 4000 }); }

  function __lbDumpErrs(tag) {
    var all = (window.__lbErrList || []).map(function (x) { return typeof x === 'string' ? x : (x && (x.where + ':' + (x.msg || x.e))) || String(x); });
    __lbLog('SWALLOWED ' + tag + ' count=' + all.length + (all.length ? ' :: ' + all.slice(-6).join(' | ') : ''));
    __lbLog('JSERRS ' + tag + ' count=' + __lbT.errs.length + (__lbT.errs.length ? ' :: ' + __lbT.errs.slice(0, 6).join(' | ') : ''));
  }

  function __lbBuildSteps() {
    __lbStep('solar-default', function () {
      var m = bodyMesh('earth');
      return 'mode=' + mode + ' camR=' + camR.toFixed(2) + ' earthMesh=' + (m ? 1 : 0) +
             ' texDone=' + (window.__texDone || 0) + '/' + (window.__texTotal || 0) + ' chips=' + chips.children.length;
    });
    __lbStep('solar-tap-earth', function () { travelTo('earth'); return 'focus=' + focusId; });
    __lbStep('solar-zoom-in', function () { camRTarget = Math.max(0.0025, bodyRadius(byId.earth) * 1.05); return 'camRTarget=' + camRTarget.toFixed(3); }, 5000);
    __lbStep('solar-zoom-max', function () { camRTarget = Math.max(0.0025, bodyRadius(byId.earth) * 0.02); return 'minZoom=' + minZoom().toFixed(4); }, 5000);
    __lbStep('solar-fitall', function () { travelHome(); camRTarget = solarFit(); return 'fit=' + solarFit().toFixed(2); }, 5000);
    __lbStep('solar-rotate', function () { theta += 1.2; return 'theta=' + theta.toFixed(2); });
    __lbStep('panel-earth', function () { travelTo('earth'); return 'bname=' + bname.textContent + ' facts=' + factsEl.children.length; });
    __lbStep('panel-mars', function () { travelTo('mars'); return 'bname=' + bname.textContent + ' facts=' + factsEl.children.length; });
    // طبقة السطح: (١) شارع عربي vector من OpenFreeMap، (٢) شارع راستر Esri لنفس المكان للمقارنة،
    // (٣) قمر صناعي Esri، (٤) قياس FPS، (٥) رجوع للكوكب.
    var __mapFps = { on: false, frames: 0, t0: 0 };
    function __mapFpsStart() {
      __mapFps.on = true; __mapFps.frames = 0; __mapFps.t0 = performance.now();
      (function loop() { if (!__mapFps.on) return; __mapFps.frames++; requestAnimationFrame(loop); })();
    }
    function __mapFpsStop() {
      __mapFps.on = false;
      var dt = (performance.now() - __mapFps.t0) / 1000;
      return 'fps=' + (dt > 0 ? (__mapFps.frames / dt).toFixed(1) : '?') + ' frames=' + __mapFps.frames + ' seconds=' + dt.toFixed(1);
    }
    __lbStep('surface-btn', function () {
      travelTo('earth');
      var sb = document.getElementById('surfbtn');
      return 'surfbtn=' + (sb ? 1 : 0) + ' label=' + (sb ? sb.textContent.slice(0, 20) : 'none');
    });
    __lbStep('surface-vector-z14', function () {
      travelTo('earth');
      var sb = document.getElementById('surfbtn');
      if (!sb) return 'NO surfbtn (panel closed)';
      sb.click();
      return 'open=' + (window.LBMap ? window.LBMap.isOpen() : 'noLBMap') + ' ' + (window.LBMap ? window.LBMap.stats() : '');
    }, 20000);
    __lbStep('surface-vector-z17', function () {
      if (window.LBMap) { window.LBMap.zoomBy(1); window.LBMap.zoomBy(1); window.LBMap.zoomBy(1); }
      return window.LBMap ? window.LBMap.stats() : 'noLBMap';
    }, 20000);
    __lbStep('surface-vector-z18', function () {
      if (window.LBMap) window.LBMap.zoomBy(1);
      return window.LBMap ? window.LBMap.stats() : 'noLBMap';
    }, 18000);
    __lbStep('surface-street-z17', function () {
      if (window.LBMap) { window.LBMap.setLayer('street'); window.LBMap.zoomBy(-1); }
      return window.LBMap ? window.LBMap.stats() : 'noLBMap';
    }, 18000);
    __lbStep('surface-sat-z17', function () {
      if (window.LBMap) window.LBMap.setLayer('sat');
      return window.LBMap ? window.LBMap.stats() : 'noLBMap';
    }, 16000);
    __lbStep('surface-cairo-z17', function () {
      if (window.LBMap) { window.LBMap.setLayer('vector'); window.LBMap.goto(30.0459, 31.2357, 17); }
      return window.LBMap ? window.LBMap.stats() : 'noLBMap';
    }, 20000);
    __lbStep('surface-desert-z18', function () {
      if (window.LBMap) { window.LBMap.setLayer('sat'); window.LBMap.goto(27.05, 27.40, 18); }
      return window.LBMap ? window.LBMap.stats() : 'noLBMap';
    }, 20000);
    __lbStep('surface-desert-zoom', function () {
      if (window.LBMap) { window.LBMap.zoomBy(1); window.LBMap.zoomBy(1); window.LBMap.zoomBy(1); }
      return window.LBMap ? window.LBMap.stats() : 'noLBMap';
    }, 20000);
    __lbStep('surface-caps-reload', function () {
      var n = window.LBMap ? window.LBMap.capsReload() : -1;
      return 'capsFromDisk=' + n + ' dump=' + (window.LBMap ? window.LBMap.capsDump() : '');
    }, 4000);
    __lbStep('surface-desert-cached', function () {
      if (window.LBMap) window.LBMap.goto(27.05, 27.40, 18);
      return window.LBMap ? window.LBMap.stats() : 'noLBMap';
    }, 16000);
    __lbStep('surface-fps-start', function () {
      if (window.LBMap) window.LBMap.setLayer('vector');
      __mapFpsStart();
      return 'measuring ' + (window.LBMap ? window.LBMap.stats() : 'noLBMap');
    }, 9000);
    __lbStep('surface-fps-report', function () { return __mapFpsStop(); }, 3000);
    __lbStep('surface-map-close', function () {
      if (window.LBMap) window.LBMap.close();
      return 'open=' + (window.LBMap ? window.LBMap.isOpen() : 'noLBMap') + ' bodyHasMapClass=' + document.body.classList.contains('mapon');
    }, 6000);
    __lbStep('panel-moon', function () { travelTo('moon'); return 'bname=' + bname.textContent + ' facts=' + factsEl.children.length; });
    __lbStep('panel-jupiter', function () { travelTo('jupiter'); return 'bname=' + bname.textContent + ' facts=' + factsEl.children.length; });
    __lbStep('panel-pluto', function () { travelTo('pluto'); return 'bname=' + bname.textContent + ' facts=' + factsEl.children.length; });
    __lbStep('sims-weights-70', function () {
      showSims();
      var kg = document.getElementById('kg'); kg.value = '٧٠';
      kg.dispatchEvent(new Event('input', { bubbles: true }));
      var w = document.getElementById('wlist');
      return 'rows=' + w.children.length + ' first=' + (w.children[0] ? w.children[0].textContent.slice(0, 28) : 'none');
    });
    __lbStep('sims-weights-120', function () {
      var kg = document.getElementById('kg'); kg.value = '120';
      kg.dispatchEvent(new Event('input', { bubbles: true }));
      var w = document.getElementById('wlist');
      return 'value=' + kg.value + ' first=' + (w.children[0] ? w.children[0].textContent.slice(0, 28) : 'none');
    });
    __lbStep('sims-yearday', function () {
      var y = document.getElementById('ylist');
      if (y && y.scrollIntoView) y.scrollIntoView({ block: 'center' });
      return 'rows=' + y.children.length + ' first=' + (y.children[0] ? y.children[0].textContent.slice(0, 46) : 'none');
    });
    __lbStep('sims-temps', function () {
      var t = document.getElementById('tlist');
      if (t && t.scrollIntoView) t.scrollIntoView({ block: 'center' });
      return 'rows=' + t.children.length + ' first=' + (t.children[0] ? t.children[0].textContent.slice(0, 30) : 'none');
    });
    __lbStep('missions', function () {
      showMissions();
      var ms = document.getElementById('missions');
      return 'visible=' + (ms.style.display) + ' cards=' + ms.querySelectorAll('.simcard').length;
    });
    __lbStep('sizes', function () {
      showSizes();
      var s = document.getElementById('szlist');
      return 'rows=' + s.children.length;
    });
    __lbStep('deepsky-default', function () {
      showDeepSky();
      return 'mode=' + mode + ' sprites=' + deepSprites.length + ' camR=' + camR.toFixed(2);
    }, 6000);
    function __lbStrip(tag) {
      var row = document.getElementById('nsrow');
      var first = row && row.children[0] ? (row.children[0].textContent || '').slice(0, 22) : 'none';
      var onb = ['neb', 'bh', 'qso'].map(function (x) {
        var e = document.getElementById('dg-' + x); return x + (e && e.classList.contains('on') ? '+' : '-');
      }).join(',');
      return tag + ' strip=' + (row ? row.children.length : -1) + ' first=' + first + ' on=' + onb +
             ' deep=' + deepSprites.length + ' neb=' + nebSprites.length + ' bhOn=' + (typeof bhTex !== 'undefined' && bhTex ? 1 : 0);
    }
    __lbStep('deepsky-neb', function () {
      var b = document.getElementById('dg-neb'); if (b) b.click();
      return __lbStrip('neb');
    }, 5000);
    __lbStep('deepsky-bh', function () {
      var b = document.getElementById('dg-bh'); if (b) b.click();
      return __lbStrip('bh');
    }, 5000);
    __lbStep('deepsky-qso', function () {
      var b = document.getElementById('dg-qso'); if (b) b.click();
      return __lbStrip('qso');
    }, 5000);
    __lbStep('galaxies', function () {
      showGalaxies();
      return 'sprites=' + galSprites.length;
    }, 6000);
    __lbStep('cosmos', function () {
      showCosmos();
      return 'stars=' + (starPos ? starPos.length : -1);
    }, 6000);
    __lbStep('labels-audit', function () {
      var vis = starLabels.filter(function (L) { return L.el.style.display !== 'none'; });
      var boxes = vis.map(function (L) { return [parseFloat(L.el.style.left) || 0, parseFloat(L.el.style.top) || 0]; });
      var ov = 0, i, j;
      for (i = 0; i < boxes.length; i++) for (j = i + 1; j < boxes.length; j++) {
        if (Math.abs(boxes[i][0] - boxes[j][0]) < 104 && Math.abs(boxes[i][1] - boxes[j][1]) < 30) ov++;
      }
      return 'visible=' + vis.length + ' overlaps=' + ov + ' total=' + starLabels.length;
    }, 3000);
    __lbStep('back-chain-open', function () {
      showSolar(); openApps(); openCab();
      return 'two screens: body=' + document.body.className;
    }, 3000);
    __lbStep('back-chain-1', function () {
      var r = window.lbBack();
      return 'back1=' + r + ' body=' + document.body.className;
    }, 3000);
    __lbStep('back-chain-2', function () {
      var r = window.lbBack();
      return 'back2=' + r + ' body=' + document.body.className;
    }, 3000);
    __lbStep('back-chain-3', function () {
      var r = window.lbBack();
      return 'back3(no panels)=' + r + ' body=' + document.body.className;
    }, 2500);
    __lbStep('rtl-audit', function () {
      var els = document.body.querySelectorAll('*'), out = 0, i, w = window.innerWidth;
      function inScroller(e) {
        for (var p = e.parentElement; p; p = p.parentElement) {
          var ox = getComputedStyle(p).overflowX;
          if (ox === 'auto' || ox === 'scroll') return true;
        }
        return false;
      }
      for (i = 0; i < els.length; i++) {
        var e = els[i];
        if (e.offsetParent === null || e.children.length) continue;
        var t = (e.textContent || '').trim();
        if (!t) continue;
        var r = e.getBoundingClientRect();
        if (r.width > 0 && (r.right > w + 2 || r.left < -2) && !inScroller(e)) out++;
      }
      __lbClipAudit('rtl');
      return 'text_outside_viewport=' + out;
    }, 2500);
    __lbStep('net-whitelist', function () {
      function probe(url, tag) {
        try {
          fetch(url, { cache: 'no-store' }).then(function (r) {
            __lbLog('NET ' + tag + ' status=' + r.status);
          }).catch(function (e) { __lbLog('NET ' + tag + ' blocked-throw=' + (e && e.name)); });
        } catch (e) { __lbLog('NET ' + tag + ' throw'); }
      }
      probe('https://example.com/', 'example.com');
      probe('https://raw.githubusercontent.com/omegalampo7-ops/lampbook-feed/main/feed.json', 'github-raw');
      probe('feed-live.json?t=' + Date.now(), 'feed-live');
      return 'three probes fired';
    }, 7000);
    __lbStep('public-videos-test', function () {
      var ids = ['duX9K1pISBM', 'M11RcyMeX2s'];
      __lbT.pv = [];
      ids.forEach(function (id, k) {
        setTimeout(function () {
          try {
            var v = (FEED && FEED.videos) ? FEED.videos.filter(function (x) { return x.id === id; })[0] : null;
            if (!v) v = { id: id, title: id, url: 'https://www.youtube.com/watch?v=' + id };
            showSolar(); openChannel(); openVideo(v);
            var vc = document.getElementById('vc-play'); if (vc) vc.click();
            var pb = document.getElementById('pl-play'); if (pb) pb.click();
            __lbLog('PUBTEST ' + id + ' started origin=' + location.origin);
          } catch (e) { __lbLog('PUBTEST ' + id + ' throw ' + (e && e.message)); }
          setTimeout(function () {
            var fail = document.body.classList.contains('plfail');
            var live = document.body.classList.contains('pllive');
            __lbLog('PUBTEST ' + id + ' live=' + live + ' fail=' + fail);
            try { closePlayer(); closeVideo(); } catch (e) {}
          }, 16000);
        }, k * 20000);
      });
      return 'testing 2 public videos, 20s apart';
    }, 45000);
    __lbStep('names-sample', function () {
      var out = [];
      try { D.stars.slice(0, 4).forEach(function (st) { out.push(starName(st)); }); } catch (e) {}
      try { ['Cyg', 'Sgr', 'Ori', 'UMa', 'Cen'].forEach(function (c) { out.push(consName(c)); }); } catch (e) {}
      try { out.push(byId.earth.name); out.push(byId.makemake.name); } catch (e) {}
      try { out.push(D.deepsky[14].n + ' / ' + D.deepsky[13].n); } catch (e) {}
      return out.join(' • ').slice(0, 320);
    }, 3000);
    __lbStep('zoom-floor-plain', function () {
      showSolar(); travelTo('makemake');
      return 'makemake_minZoom=' + minZoom().toFixed(4) + ' r=' + bodyRadius(byId.makemake).toFixed(4);
    }, 4000);
    __lbStep('zoom-floor-earth', function () {
      travelTo('earth');
      return 'earth_minZoom=' + minZoom().toFixed(4) + ' r=' + bodyRadius(byId.earth).toFixed(4);
    }, 4000);
    __lbStep('back-solar', function () {
      showSolar();
      return 'mode=' + mode + ' chips=' + chips.children.length;
    }, 5000);
    __lbStep('back-home-btn', function () {
      var h = document.getElementById('home'); if (h) h.click();
      return 'focus=' + focusId;
    });
    // ===== دفعة ٢: ٧–١١ (كنوز، إنجازات، تطبيقات، قناة، تكبير أقصى) =====
    __lbStep('treasures-open-first', function () {
      showSolar();
      var vt = visibleTreasures();
      if (!vt.length) return 'treasures=0';
      openTreasure(vt[0]);
      return 'visible=' + vt.length + ' opened=' + (vt[0].t || vt[0].title || vt[0].id || '?') +
             ' body=' + document.body.className;
    }, 4500);
    __lbStep('treasures-close', function () {
      closeTreasure();
      return 'body=' + document.body.className;
    }, 2500);
    __lbStep('cabinet', function () {
      openCab();
      var b = document.getElementById('cab-body');
      return 'cabopen=' + document.body.classList.contains('cabopen') + ' rows=' + (b ? b.children.length : -1);
    }, 4000);
    __lbStep('apps-section', function () {
      openApps();
      var b = document.getElementById('apps-body');
      return 'appsopen=' + document.body.classList.contains('appsopen') + ' rows=' + (b ? b.children.length : -1);
    }, 4000);
    __lbStep('channel', function () {
      openChannel();
      var b = document.getElementById('chv-body');
      return 'chon=' + document.body.classList.contains('chon') + ' rows=' + (b ? b.children.length : -1);
    }, 5000);
    __lbStep('channel-video', function () {
      var v = (FEED && FEED.videos && FEED.videos[0]) || (window.LBFEED && window.LBFEED.videos && window.LBFEED.videos[0]) || null;
      if (!v) return 'no-video-object videos=' + (FEED && FEED.videos ? FEED.videos.length : 'none');
      openVideo(v);
      var f = document.getElementById('pl-frame');
      return 'vfocus=' + document.body.classList.contains('vfocus') + ' frame=' + (f ? (f.getAttribute('src') || 'empty').slice(0, 40) : 'none');
    }, 4000);
    __lbStep('video-play-attempt', function () {
      // زرار الكارت الأول (vc-play) هو اللي بيفتح المشغّل، وبعدين زرار التشغيل (pl-play) بيحمّل الإنبد
      var vc = document.getElementById('vc-play');
      if (vc) vc.click();
      var on = document.body.classList.contains('plon');
      var pb = document.getElementById('pl-play');
      if (on && pb) pb.click();
      return 'card-play=' + (vc ? 1 : 0) + ' plon=' + on + ' src=' +
             (document.getElementById('pl-frame').getAttribute('src') || '').slice(0, 60);
    }, 16000);
    __lbStep('video-after-18s', function () {
      var b = document.body;
      var ext = document.getElementById('pl-ext');
      return 'plon=' + b.classList.contains('plon') + ' pllive=' + b.classList.contains('pllive') +
             ' plfail=' + b.classList.contains('plfail') + ' ext=' + (ext ? (ext.getAttribute('href') || '').slice(0, 50) : 'none');
    }, 3000);
    __lbStep('back-to-solar', function () {
      try { closePlayer(); } catch (e) {}
      try { closeVideo(); } catch (e) {}
      try { closeChannel(); } catch (e) {}
      try { closeCab(); } catch (e) {}
      try { closeApps(); } catch (e) {}
      showSolar();
      return 'body=' + document.body.className + ' mode=' + mode;
    }, 4000);
    __lbStep('zoom-max-earth', function () {
      travelTo('earth'); camRTarget = minZoom();
      return 'camRTarget=' + camRTarget.toFixed(4) + ' minZoom=' + minZoom().toFixed(4);
    }, 6000);
  }

  function __lbSweep() {
    var ids = BODIES.map(function (b) { return b.id; }), i = 0, bad = 0;
    (function next() {
      if (i >= ids.length) { __lbLog('SWEEP done bad=' + bad + ' of=' + ids.length); return; }
      var id = ids[i++], threw = '';
      try { travelTo(id); } catch (e) { threw = String(e && e.message); bad++; }
      setTimeout(function () {
        var m = null, camv = -1;
        try { m = bodyMesh(id); camv = camR; } catch (e) {}
        var ok = !threw && focusId === id && m && isFinite(camv);
        if (!ok) bad++;
        // المسافة الفعلية بين الكاميرا والجسم بعد ما الطيران يخلص (fly = 1500ms): رقم، مش بالعين
        var dd = -1, dtarget = -1;
        try { dd = camera.position.distanceTo(worldPos(id)); dtarget = camRTarget; } catch (e2) {}
        __lbLog('SWEEP ' + id + ' ok=' + (ok ? 1 : 0) + ' cam=' + (isFinite(camv) ? camv.toFixed(3) : 'x') +
                ' dist=' + (dd >= 0 ? dd.toFixed(3) : 'x') + ' want=' + (dtarget >= 0 ? dtarget.toFixed(3) : 'x') +
                ' mesh=' + (m ? 1 : 0) + ' name=' + (bname.textContent || '').slice(0, 14) + (threw ? ' THROW=' + threw : ''));
        next();
      }, 2300);
    })();
  }

  function __lbRun() {
    __lbBuildSteps();
    __lbLog('START steps=' + __lbSteps.length + ' build=' + (window.__lbBuild || '?') + ' dpr=' + (window.devicePixelRatio || 1) +
            ' wh=' + window.innerWidth + 'x' + window.innerHeight);
    __lbDumpErrs('boot');
    var i = 0;
    (function next() {
      if (i >= __lbSteps.length) {
        __lbSweep();
        setTimeout(function () { __lbTextAudit('final'); __lbClipAudit('final'); __lbDumpErrs('final'); __lbLog('FINISH'); }, 14000);
        return;
      }
      var st = __lbSteps[i], d = '';
      try { d = st.fn() || ''; } catch (e) { d = 'THROW ' + (e && e.message); __lbT.errs.push('STEP ' + st.name + ': ' + (e && e.message)); }
      __lbLog('READY ' + i + ' ' + st.name + ' :: ' + d);
      __lbTextAudit(st.name);
      i++;
      setTimeout(next, st.dwell);
    })();
  }

  if (__lbT.on) setTimeout(function () { try { __lbRun(); } catch (e) { __lbLog('RUNFAIL ' + (e && e.message)); } }, 5000);
  // وضع مخصوص لاختبار زرار الرجوع الحقيقي: بيفتح الخزانة وبعدين يستنى، والسكربت بيدوس رجوع
  if (/test-back/.test(location.hash || '')) {
    setTimeout(function () {
      try { openCab(); __lbLog('BACKTEST ready body=' + document.body.className); } catch (e) { __lbLog('BACKTEST fail ' + (e && e.message)); }
    }, 9000);
  }

  window.addEventListener('resize', resize);
})();
