// Beija Flor — captura del pulso por Web Bluetooth, con cola local.
// Es un hook de LiveView (phx-hook="PulsoCaptura") para la página /yo.
// Cada medida se guarda primero en este dispositivo (IndexedDB) y solo se borra
// cuando el servidor confirma que la tiene. Sin conexión, la cola crece y se
// sube sola al volver. Lectura del sensor adaptada de Sensocto (sensores/sensocto).
//
// Además manda en directo, por la conexión de LiveView, el pulso, el movimiento del
// dispositivo y el lugar. Eso no pasa por la cola: lo que no sale en el momento, no sale
// (el pulso sí, por su camino de siempre).
export const PulsoCaptura = {
  mounted() {
  var hook = this;
  var $ = function (id) { return document.getElementById(id); };
  var LOTE = 500, CADA_MS = 15000;
  var token = '';
  try { token = localStorage.getItem('bf-token') || ''; } catch (e) {}
  var dbp = null, subiendo = false, dispositivo = null, quiereConexion = false, reintento = 0, candado = null;
  // El estado del sensor, que se le dice al servidor para que cualquiera lo vea en la portada:
  // offline, connecting, reconnecting, no_contact, buffering, streaming.
  var estadoSensor = null, subidaFalla = false, enCola = 0;
  var NOMBRES = { offline: 'sin conexión', connecting: 'conectando', reconnecting: 'reconectando', no_contact: 'no toca la piel', buffering: 'guardando para subir', streaming: 'en directo' };
  function ponerEstado(e) {
    if (e === estadoSensor) return;
    estadoSensor = e;
    $('estado').textContent = 'Estado: ' + NOMBRES[e];
    decirEstado();
  }
  function decirEstado() { if (estadoSensor && dentro) hook.pushEvent('estado', { estado: estadoSensor }); }
  // Con pulso llegando: en directo si sube bien y no hay atraso; si no, se está guardando aquí.
  function estadoConPulso() { return (subidaFalla || !dentro || enCola > 60) ? 'buffering' : 'streaming'; }

  // ---------- cola local ----------
  function abrir() {
    if (dbp) return dbp;
    dbp = new Promise(function (ok, mal) {
      var r = indexedDB.open('beijaflor-pulso', 1);
      r.onupgradeneeded = function () { r.result.createObjectStore('cola', { keyPath: 't' }); };
      r.onsuccess = function () { ok(r.result); };
      r.onerror = function () { mal(r.error); };
    });
    return dbp;
  }
  function tx(modo, fn) {
    return abrir().then(function (db) {
      return new Promise(function (ok, mal) {
        var t = db.transaction('cola', modo), out;
        out = fn(t.objectStore('cola'));
        t.oncomplete = function () { ok(out && 'result' in out ? out.result : undefined); };
        t.onerror = t.onabort = function () { mal(t.error); };
      });
    });
  }
  var encolar = function (m) { return tx('readwrite', function (s) { return s.put(m); }); };
  var primeras = function (n) { return tx('readonly', function (s) { return s.getAll(null, n); }); };
  var contar = function () { return tx('readonly', function (s) { return s.count(); }); };
  var borrar = function (ms) { return tx('readwrite', function (s) { ms.forEach(function (m) { s.delete(m.t); }); }); };

  // ---------- subida ----------
  function api(ruta, opciones) {
    opciones = opciones || {};
    opciones.headers = Object.assign({ 'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json' }, opciones.headers);
    return fetch(ruta, opciones);
  }
  function pintarCola() { return contar().then(function (n) { enCola = n; $('cola').textContent = String(n); }); }
  function subir() {
    if (subiendo || !token) return Promise.resolve();
    subiendo = true;
    return primeras(LOTE).then(function (ms) {
      if (!ms.length) return false;
      return api('/api/pulso', { method: 'POST', body: JSON.stringify({ muestras: ms }) }).then(function (r) {
        if (r.status === 401) { subidaFalla = true; $('red').textContent = 'Token incorrecto. Los datos siguen guardados aquí.'; return false; }
        if (!r.ok) { subidaFalla = true; $('red').textContent = 'El servidor respondió ' + r.status + '. Los datos siguen guardados aquí.'; return false; }
        return borrar(ms).then(function () {
          subidaFalla = false;
          $('red').textContent = 'Último envío: ' + new Date().toLocaleTimeString();
          return ms.length === LOTE; // quedan más
        });
      });
    }).catch(function () {
      subidaFalla = true;
      $('red').textContent = 'Sin conexión. Guardando aquí; se subirá al volver.';
      return false;
    }).then(function (mas) {
      subiendo = false;
      return pintarCola().then(function () { if (mas) return subir(); });
    });
  }

  // ---------- sensor ----------
  // Heart Rate Measurement (0x2A37): flags, pulso en 8 o 16 bits, energía opcional, intervalos RR.
  function leerPulso(dv) {
    var flags = dv.getUint8(0), i = 1, hr;
    if (flags & 0x01) { hr = dv.getUint16(i, true); i += 2; } else { hr = dv.getUint8(i); i += 1; }
    var sinContacto = (flags & 0x04) && !(flags & 0x02);
    if (flags & 0x08) i += 2;
    var rr = [];
    if (flags & 0x10) for (; i + 1 < dv.byteLength; i += 2) rr.push(Math.round(dv.getUint16(i, true) * 1000 / 1024));
    return { hr: hr, rr: rr, sinContacto: !!sinContacto };
  }
  function alLatir(ev) {
    var p = leerPulso(ev.target.value);
    if (p.sinContacto || p.hr < 20 || p.hr > 250) { $('pulso').textContent = '—'; $('sensor').textContent = 'El sensor no toca la piel.'; ponerEstado('no_contact'); return; }
    ponerEstado(estadoConPulso());
    $('pulso').textContent = String(p.hr);
    $('sensor').textContent = 'Conectado: ' + (dispositivo && dispositivo.name || 'sensor');
    var m = { t: Date.now(), hr: p.hr };
    vivo({ t: m.t, hr: p.hr });
    var rr = p.rr.filter(function (x) { return x > 100 && x < 5000; });
    if (rr.length) m.rr = rr;
    encolar(m).then(pintarCola);
  }
  function conectarGatt() {
    $('sensor').textContent = 'Conectando…';
    ponerEstado(reintento > 0 ? 'reconnecting' : 'connecting');
    return dispositivo.gatt.connect().then(function (srv) {
      reintento = 0;
      srv.getPrimaryService('battery_service').then(function (s) { return s.getCharacteristic('battery_level'); })
        .then(function (c) { return c.readValue(); })
        .then(function (v) { $('bateria').textContent = v.getUint8(0) + ' %'; })
        .catch(function () { $('bateria').textContent = '—'; });
      return srv.getPrimaryService('heart_rate');
    }).then(function (s) { return s.getCharacteristic('heart_rate_measurement'); })
      .then(function (c) { c.addEventListener('characteristicvaluechanged', alLatir); return c.startNotifications(); })
      .then(function () { $('sensor').textContent = 'Conectado: ' + (dispositivo.name || 'sensor'); });
  }
  function reconectar() {
    if (!quiereConexion || !dispositivo) return;
    var espera = Math.min(30000, 1000 * Math.pow(2, reintento++));
    $('sensor').textContent = 'Sensor desconectado. Reintentando…';
    ponerEstado('reconnecting');
    $('pulso').textContent = '—';
    setTimeout(function () { if (quiereConexion) conectarGatt().catch(reconectar); }, espera);
  }
  function conectar() {
    if (!navigator.bluetooth) { $('sensor').textContent = 'Este navegador no tiene Web Bluetooth. Usa Chrome o Edge en Android, Mac o Windows (en iPhone no funciona).'; return; }
    navigator.bluetooth.requestDevice({ filters: [{ services: ['heart_rate'] }, { namePrefix: 'Polar' }], optionalServices: ['heart_rate', 'battery_service'] })
      .then(function (d) {
        dispositivo = d; quiereConexion = true;
        d.addEventListener('gattserverdisconnected', reconectar);
        if (navigator.storage && navigator.storage.persist) navigator.storage.persist();
        if (navigator.wakeLock) navigator.wakeLock.request('screen').then(function (c) { candado = c; }).catch(function () {});
        $('conectar').hidden = true; $('soltar').hidden = false;
        return conectarGatt();
      }).catch(function (e) { if (dispositivo) reconectar(); else $('sensor').textContent = 'No se eligió sensor.'; });
  }
  function soltar() {
    quiereConexion = false;
    if (dispositivo && dispositivo.gatt.connected) dispositivo.gatt.disconnect();
    if (candado) { candado.release(); candado = null; }
    $('conectar').hidden = false; $('soltar').hidden = true;
    $('sensor').textContent = 'Sin sensor.'; $('pulso').textContent = '—';
    ponerEstado('offline');
  }

  // ---------- en directo ----------
  var dentro = false;
  function entrar() {
    dentro = false;
    if (!token) { $('directo').textContent = 'Pon el token para mandar en directo.'; return; }
    hook.pushEvent('entrar', { token: token }, function (r) {
      dentro = !!(r && r.ok);
      decirEstado();
      $('directo').textContent = dentro ? 'Mandando en directo lo que esté activado.' : 'Token incorrecto: no se manda en directo.';
    });
  }
  function vivo(m) { if (dentro) hook.pushEvent('vivo', m); }
  var r1 = function (x) { return Math.round(x * 10) / 10; };
  var r2 = function (x) { return Math.round(x * 100) / 100; };
  function hora(t) { return new Date(t).toLocaleTimeString(); }
  // Lo que el servidor reparte, venga de este dispositivo o de otro.
  function eco(m) {
    if (m.hr) $('eco-pulso').textContent = 'Pulso: ' + m.hr + ' latidos/min (' + hora(m.t) + ')';
    if (m.imu) {
      var i = m.imu, partes = [];
      if (i.mov != null) partes.push((i.mov >= 0.6 ? 'en movimiento' : 'quieto') + ' (' + r2(i.mov) + ' m/s²)');
      if (i.a) partes.push('aceleración ' + i.a.join(', '));
      if (i.o) partes.push('orientación ' + i.o.map(Math.round).join('°, ') + '°');
      $('eco-imu').textContent = 'Movimiento: ' + partes.join(' · ') + ' (' + hora(m.t) + ')';
    }
    if (m.lugar) {
      var l = m.lugar, e = $('eco-lugar');
      e.textContent = 'Lugar: ';
      var a = document.createElement('a');
      a.href = 'https://www.openstreetmap.org/?mlat=' + l.lat + '&mlon=' + l.lon + '#map=17/' + l.lat + '/' + l.lon;
      a.target = '_blank'; a.rel = 'noopener';
      a.textContent = l.lat.toFixed(5) + ', ' + l.lon.toFixed(5);
      e.appendChild(a);
      e.appendChild(document.createTextNode((l.prec != null ? ' ±' + Math.round(l.prec) + ' m' : '') +
        (l.vel != null ? ' · ' + r1(l.vel * 3.6) + ' km/h' : '') + ' (' + hora(m.t) + ')'));
    }
  }

  // ---------- movimiento (acelerómetro y giroscopio del dispositivo) ----------
  // Cinco veces por segundo se manda lo último; una vez por segundo va además cuánto se ha
  // movido en ese segundo (sin contar la gravedad), y esa es la que el servidor guarda.
  var imuReloj = null, imuUlt = null, imuOri = null, imuSuma = 0, imuN = 0, imuVuelta = 0, imuLlego = false;
  function alMover(ev) {
    imuLlego = true;
    var g = ev.accelerationIncludingGravity, s = ev.acceleration, r = ev.rotationRate;
    imuUlt = {
      a: g && g.x != null ? [r2(g.x), r2(g.y), r2(g.z)] : null,
      g: r && r.alpha != null ? [r1(r.alpha), r1(r.beta), r1(r.gamma)] : null
    };
    if (s && s.x != null) { imuSuma += s.x * s.x + s.y * s.y + s.z * s.z; imuN++; }
  }
  function alOrientar(ev) { if (ev.alpha != null) imuOri = [r1(ev.alpha), r1(ev.beta), r1(ev.gamma)]; }
  function imuTic() {
    if (!imuUlt) return;
    var imu = {}, m = { t: Date.now(), imu: imu };
    if (imuUlt.a) imu.a = imuUlt.a;
    if (imuUlt.g) imu.g = imuUlt.g;
    if (imuOri) imu.o = imuOri;
    if (++imuVuelta % 5 === 0) {
      if (imuN) { imu.mov = r2(Math.sqrt(imuSuma / imuN)); $('imu-barra').style.width = Math.min(100, imu.mov * 20) + '%'; }
      imuSuma = 0; imuN = 0;
      m.guardar = true;
      $('imu').textContent = (imu.mov != null ? (imu.mov >= 0.6 ? 'En movimiento' : 'Quieto') + ' (' + imu.mov + ' m/s²)' : 'Activo') +
        (imu.a ? ' · aceleración ' + imu.a.join(', ') : '');
    }
    vivo(m);
  }
  function imuEmpezar() {
    window.addEventListener('devicemotion', alMover);
    window.addEventListener('deviceorientation', alOrientar);
    imuReloj = setInterval(imuTic, 200);
    $('imu-activar').hidden = true; $('imu-parar').hidden = false;
    $('imu').textContent = 'Esperando al sensor…';
    setTimeout(function () {
      if (imuReloj && !imuLlego) $('imu').textContent = 'Este dispositivo no da datos de movimiento (los ordenadores no suelen tener el sensor). Ábrelo en el móvil.';
    }, 2500);
  }
  function imuActivar() {
    if (typeof DeviceMotionEvent === 'undefined') { $('imu').textContent = 'Este navegador no tiene sensores de movimiento.'; return; }
    // En iPhone hay que pedir permiso, y solo vale al tocar un botón.
    if (typeof DeviceMotionEvent.requestPermission === 'function') {
      DeviceMotionEvent.requestPermission().then(function (r) {
        if (r === 'granted') imuEmpezar(); else $('imu').textContent = 'Sin permiso para el movimiento.';
      }).catch(function () { $('imu').textContent = 'No se pudo pedir permiso para el movimiento.'; });
    } else imuEmpezar();
  }
  function imuParar() {
    window.removeEventListener('devicemotion', alMover);
    window.removeEventListener('deviceorientation', alOrientar);
    if (imuReloj) { clearInterval(imuReloj); imuReloj = null; }
    imuUlt = null; imuLlego = false;
    $('imu-activar').hidden = false; $('imu-parar').hidden = true;
    $('imu').textContent = 'Sin activar.'; $('imu-barra').style.width = '0';
  }

  // ---------- lugar ----------
  var lugarId = null;
  function lugarActivar() {
    if (!navigator.geolocation) { $('lugar').textContent = 'Este navegador no da el lugar.'; return; }
    $('lugar').textContent = 'Buscando…';
    $('lugar-activar').hidden = true; $('lugar-parar').hidden = false;
    lugarId = navigator.geolocation.watchPosition(function (p) {
      var c = p.coords, l = { lat: c.latitude, lon: c.longitude, prec: c.accuracy };
      if (c.altitude != null) l.alt = c.altitude;
      if (c.speed != null && c.speed >= 0) l.vel = c.speed;
      if (c.heading != null && !isNaN(c.heading)) l.rumbo = c.heading;
      $('lugar').textContent = c.latitude.toFixed(5) + ', ' + c.longitude.toFixed(5) + ' ±' + Math.round(c.accuracy) + ' m';
      vivo({ t: Date.now(), lugar: l, guardar: true });
    }, function (e) {
      $('lugar').textContent = e.code === 1 ? 'Sin permiso para el lugar.' : 'No se pudo saber el lugar. Se sigue intentando.';
      if (e.code === 1) lugarParar(true);
    }, { enableHighAccuracy: true, maximumAge: 2000, timeout: 30000 });
  }
  function lugarParar(dejarTexto) {
    if (lugarId != null) { navigator.geolocation.clearWatch(lugarId); lugarId = null; }
    $('lugar-activar').hidden = false; $('lugar-parar').hidden = true;
    if (dejarTexto !== true) $('lugar').textContent = 'Sin activar.';
  }

  // ---------- estado en el servidor y pausa ----------
  function estado() {
    if (!token) { $('servidor').textContent = 'Pon el token para poder subir.'; return; }
    api('/api/pulso/yo').then(function (r) {
      if (r.status === 401) { $('servidor').textContent = 'Token incorrecto.'; return; }
      return r.json().then(function (e) {
        $('servidor').textContent = e.total + ' medidas en el servidor' + (e.ultimo ? ', la última de las ' + new Date(e.ultimo).toLocaleTimeString() : '') +
          '. Se publican con ' + e.retraso_min + ' min de retraso.';
        $('pausa').textContent = e.pausado ? 'Reanudar publicación' : 'Pausar publicación';
        $('pausa').dataset.pausado = e.pausado ? '1' : '0';
        $('publico').textContent = e.pausado ? 'EN PAUSA: nadie ve tu pulso.' : 'Publicando.';
      });
    }).catch(function () { $('servidor').textContent = 'Sin conexión con el servidor.'; });
  }
  function pausa() {
    var nuevo = $('pausa').dataset.pausado !== '1';
    api('/api/pulso/pausa', { method: 'POST', body: JSON.stringify({ pausado: nuevo }) }).then(estado)
      .catch(function () { $('publico').textContent = 'No se pudo cambiar: sin conexión.'; });
  }

  $('token').value = token;
  $('guardar').addEventListener('click', function () {
    token = $('token').value.trim();
    try { localStorage.setItem('bf-token', token); } catch (e) {}
    estado(); subir(); entrar();
  });
  $('imu-activar').addEventListener('click', imuActivar);
  $('imu-parar').addEventListener('click', imuParar);
  $('lugar-activar').addEventListener('click', lugarActivar);
  $('lugar-parar').addEventListener('click', lugarParar);
  hook.handleEvent('eco', eco);
  hook.entrar = entrar;
  $('conectar').addEventListener('click', conectar);
  $('soltar').addEventListener('click', soltar);
  $('pausa').addEventListener('click', pausa);
  document.addEventListener('visibilitychange', function () {
    if (document.visibilityState === 'visible' && quiereConexion && navigator.wakeLock) navigator.wakeLock.request('screen').then(function (c) { candado = c; }).catch(function () {});
  });
  hook.t1 = setInterval(subir, CADA_MS);
  hook.t2 = setInterval(estado, 60000);
  // El estado se repite cada poco: si esta página se cierra o se queda sin red, el servidor
  // deja de oírla y lo dice («sin noticias»).
  hook.t3 = setInterval(decirEstado, 10000);
  window.addEventListener('online', subir);
  hook.limpiar = function () {
    clearInterval(hook.t1); clearInterval(hook.t2); clearInterval(hook.t3);
    window.removeEventListener('online', subir);
    quiereConexion = false;
    imuParar(); lugarParar();
    if (dispositivo && dispositivo.gatt.connected) dispositivo.gatt.disconnect();
    if (candado) { candado.release(); candado = null; }
  };
  pintarCola(); estado(); subir(); entrar();
  },
  // Si la conexión se cae y vuelve, el servidor ya no sabe quién es esta página.
  reconnected() { if (this.entrar) this.entrar(); },
  destroyed() { if (this.limpiar) this.limpiar(); }
};
