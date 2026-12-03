'use strict';

const {test, describe} = require('node:test');
const assert = require('node:assert/strict');
const {
  FID_DADO_DE_BAJA,
  formatearPrecio,
  textoDonacion,
  donacionAvisable,
  mensajesDonacion,
  fidsDadosDeBaja,
} = require('../aviso');

const donacion = {
  tipo: 'donacion',
  detalle: 'Donación a Ana',
  monto: 1500,
  fecha: new Date(),
  usuarioId: 'fan-1',
  comision: 0,
  donante: 'Pedro',
  artistaId: 'ana',
};

describe('formatearPrecio (igual que en la app)', () => {
  test('separa miles y redondea', () => {
    assert.equal(formatearPrecio(500), '$500');
    assert.equal(formatearPrecio(1500), '$1.500');
    assert.equal(formatearPrecio(48302.4), '$48.302');
    assert.equal(formatearPrecio(1234567), '$1.234.567');
  });
});

describe('textoDonacion (igual que el aviso local)', () => {
  test('con donante', () => {
    assert.deepEqual(textoDonacion(1500, 'Pedro'), {
      titulo: 'Recibiste una donación',
      cuerpo: 'Pedro te donó $1.500',
    });
  });

  test('anónima', () => {
    assert.equal(
      textoDonacion(500, '').cuerpo,
      'Alguien te donó $500 de forma anónima',
    );
  });
});

describe('donacionAvisable', () => {
  test('una donación con artista y monto', () => {
    assert.deepEqual(donacionAvisable(donacion), {
      artistaId: 'ana',
      monto: 1500,
      donante: 'Pedro',
    });
  });

  test('sin donante, o con donante que no es texto, es anónima', () => {
    assert.equal(donacionAvisable({...donacion, donante: ''}).donante, '');
    assert.equal(donacionAvisable({...donacion, donante: '  '}).donante, '');
    assert.equal(donacionAvisable({...donacion, donante: undefined}).donante, '');
    assert.equal(donacionAvisable({...donacion, donante: 7}).donante, '');
  });

  test('una venta no se avisa', () => {
    assert.equal(donacionAvisable({...donacion, tipo: 'venta'}), null);
  });

  test('sin artista (documento viejo) no se avisa', () => {
    assert.equal(donacionAvisable({...donacion, artistaId: ''}), null);
    assert.equal(donacionAvisable({...donacion, artistaId: undefined}), null);
  });

  test('un monto inválido no se avisa', () => {
    for (const monto of [0, -5, NaN, Infinity, '1500', undefined]) {
      assert.equal(donacionAvisable({...donacion, monto}), null, String(monto));
    }
  });

  test('sin datos no se avisa', () => {
    assert.equal(donacionAvisable(undefined), null);
    assert.equal(donacionAvisable(null), null);
  });
});

describe('mensajesDonacion', () => {
  test('un mensaje por FID, con el contrato de docs/PUSH.md', () => {
    const mensajes = mensajesDonacion(['fid-1', 'fid-2'], donacionAvisable(donacion));
    assert.equal(mensajes.length, 2);
    assert.deepEqual(mensajes[0], {
      fid: 'fid-1',
      notification: {title: 'Recibiste una donación', body: 'Pedro te donó $1.500'},
      data: {destino: 'ventas'},
      android: {notification: {channelId: 'donaciones_recibidas'}},
    });
    assert.equal(mensajes[1].fid, 'fid-2');
  });
});

describe('fidsDadosDeBaja', () => {
  const error = (code) => ({success: false, error: {code}});

  test('solo los FIDs que FCM dio de baja', () => {
    const respuesta = {
      responses: [
        {success: true},
        error(FID_DADO_DE_BAJA),
        error('messaging/internal-error'),
        error(FID_DADO_DE_BAJA),
      ],
    };
    assert.deepEqual(fidsDadosDeBaja(['a', 'b', 'c', 'd'], respuesta), ['b', 'd']);
  });

  test('si todo salió bien, ninguno', () => {
    assert.deepEqual(
      fidsDadosDeBaja(['a'], {responses: [{success: true}]}),
      [],
    );
  });
});
