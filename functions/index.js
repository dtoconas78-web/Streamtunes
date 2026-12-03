'use strict';

// Cloud Functions de StreamTunes. Ver docs/PUSH.md, fase 2.

const {initializeApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {getMessaging} = require('firebase-admin/messaging');
const {setGlobalOptions, logger} = require('firebase-functions/v2');
const {onDocumentCreated} = require('firebase-functions/v2/firestore');
const {
  COLECCION_MOVIMIENTOS,
  COLECCION_DISPOSITIVOS,
  donacionAvisable,
  mensajesDonacion,
  fidsDadosDeBaja,
} = require('./aviso');

initializeApp();

// La región tiene que ser la de la base de Firestore (consola → Firestore →
// la ubicación aparece arriba). Si no coincide, el deploy falla.
const REGION = 'us-central1';

// Tope de instancias: un pico de donaciones no puede disparar el costo.
setGlobalOptions({region: REGION, maxInstances: 10});

/**
 * Cuando se registra una donación, avisa por push a los dispositivos del
 * artista que la recibe (`dispositivos` con ese `artistaId`).
 *
 * Firestore puede disparar la función más de una vez para el mismo documento
 * (rara vez): en ese caso el artista recibiría el aviso repetido. No se
 * reintenta ante errores, para no duplicar avisos.
 */
exports.avisarDonacion = onDocumentCreated(
  `${COLECCION_MOVIMIENTOS}/{movimientoId}`,
  async (evento) => {
    const donacion = donacionAvisable(evento.data && evento.data.data());
    if (!donacion) return;

    const db = getFirestore();
    const dispositivos = await db
      .collection(COLECCION_DISPOSITIVOS)
      .where('artistaId', '==', donacion.artistaId)
      .get();
    if (dispositivos.empty) return;

    const fids = dispositivos.docs.map((d) => d.id);
    const respuesta = await getMessaging().sendEach(
      mensajesDonacion(fids, donacion),
    );

    const muertos = fidsDadosDeBaja(fids, respuesta);
    await Promise.all(
      muertos.map((fid) => db.collection(COLECCION_DISPOSITIVOS).doc(fid).delete()),
    );

    logger.info('Aviso de donación', {
      movimientoId: evento.params.movimientoId,
      dispositivos: fids.length,
      enviados: respuesta.successCount,
      dadosDeBaja: muertos.length,
    });
    respuesta.responses.forEach((r, i) => {
      if (!r.success && !muertos.includes(fids[i])) {
        logger.warn('No se pudo avisar a un dispositivo', {
          codigo: r.error && r.error.code,
        });
      }
    });
  },
);
