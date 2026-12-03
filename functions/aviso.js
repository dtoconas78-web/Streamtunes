'use strict';

// Lógica del aviso de donación, sin Firebase: así se prueba con `node --test`.
// El contrato del mensaje está en docs/PUSH.md.

/** Colección donde la app registra las donaciones (y las ventas). */
const COLECCION_MOVIMIENTOS = 'movimientos';

/** Colección donde la app guarda los dispositivos (`dispositivos/{fid}`). */
const COLECCION_DISPOSITIVOS = 'dispositivos';

/** Código de FCM para un FID dado de baja: hay que borrar su documento. */
const FID_DADO_DE_BAJA = 'messaging/installation-id-not-registered';

// Agrega puntos de miles (48302 -> "48.302"). Igual que formatearMiles en
// lib/utils/formatos.dart.
function formatearMiles(numero) {
  const texto = String(numero);
  let resultado = '';
  for (let i = 0; i < texto.length; i++) {
    if (i > 0 && (texto.length - i) % 3 === 0) resultado += '.';
    resultado += texto[i];
  }
  return resultado;
}

/** "$15.000". Igual que formatearPrecio en lib/utils/formatos.dart. */
function formatearPrecio(valor) {
  return `$${formatearMiles(Math.round(valor))}`;
}

/**
 * Mismo texto que el aviso local (textoDonacionRecibida en
 * lib/services/servicio_recordatorios.dart): el artista ve lo mismo con la
 * app abierta o cerrada.
 */
function textoDonacion(monto, donante) {
  const precio = formatearPrecio(monto);
  return {
    titulo: 'Recibiste una donación',
    cuerpo: donante
      ? `${donante} te donó ${precio}`
      : `Alguien te donó ${precio} de forma anónima`,
  };
}

/**
 * Los datos del aviso si el movimiento es una donación avisable, o null.
 * Los documentos los escribe la app (Movimiento.toMap): se validan igual,
 * porque un documento viejo o mal formado no tiene que romper la función.
 */
function donacionAvisable(datos) {
  if (!datos || datos.tipo !== 'donacion') return null;
  const {artistaId, monto, donante} = datos;
  if (typeof artistaId !== 'string' || artistaId === '') return null;
  if (typeof monto !== 'number' || !Number.isFinite(monto) || monto <= 0) {
    return null;
  }
  return {
    artistaId,
    monto,
    donante: typeof donante === 'string' ? donante.trim() : '',
  };
}

/** Un mensaje por dispositivo del artista. */
function mensajesDonacion(fids, donacion) {
  const {titulo, cuerpo} = textoDonacion(donacion.monto, donacion.donante);
  return fids.map((fid) => ({
    fid,
    notification: {title: titulo, body: cuerpo},
    data: {destino: 'ventas'},
    android: {notification: {channelId: 'donaciones_recibidas'}},
  }));
}

/**
 * Los FIDs que FCM dio por dados de baja, según la respuesta de sendEach
 * (en el mismo orden que los mensajes). Los demás errores no borran nada:
 * pueden ser pasajeros.
 */
function fidsDadosDeBaja(fids, respuesta) {
  return respuesta.responses.flatMap((r, i) =>
    !r.success && r.error && r.error.code === FID_DADO_DE_BAJA ? [fids[i]] : [],
  );
}

module.exports = {
  COLECCION_MOVIMIENTOS,
  COLECCION_DISPOSITIVOS,
  FID_DADO_DE_BAJA,
  formatearPrecio,
  textoDonacion,
  donacionAvisable,
  mensajesDonacion,
  fidsDadosDeBaja,
};
