# Notificaciones push

Avisos que manda el servidor con Firebase Cloud Messaging (FCM), también con
la app cerrada. Las notificaciones locales (pausa, recordatorio del concierto,
controles de música) siguen igual.

| Fase | Qué | Estado |
|---|---|---|
| 1 | La app recibe push y registra el dispositivo | Hecha |
| 2 | Cloud Functions: aviso de donación al artista | Código listo y probado en emuladores. Falta publicarla: necesita el plan Blaze |
| 3 | Conciertos nuevos para quienes siguen al artista (topics) | Pendiente: acordar con el Compañero 2 |
| 4 | iOS (clave APNs, cuenta de Apple Developer) | Pendiente |
| 5 | Limpieza de avisos duplicados y prueba en el teléfono | Pendiente |

## Cómo funciona en la app

Solo en Android, con Firebase inicializado (`Capacidades.plataformaConPush`,
`inicializarPush()` en `lib/inyeccion.dart`).

- **Registro** (`services/push/registro_dispositivo.dart`). Con sesión de
  Firebase y las notificaciones activas en Configuración, la app registra el
  dispositivo en FCM y guarda su **FID** (Firebase Installation ID) en
  `dispositivos/{fid}`. FCM reemplazó el token por el FID: es lo que el
  servidor usa como destino.
  - Al cerrar sesión o apagar las notificaciones, borra el documento y da de
    baja el dispositivo en FCM. Así, en un celular compartido no siguen
    llegando los avisos del usuario anterior.
  - El FID es de la instalación: la baja lo desactiva, pero **no cambia**.
    Si entra otro usuario, el registro vuelve a activar el mismo FID y pisa
    el documento con el uid nuevo. Por eso las reglas dejan escribir un
    documento de `dispositivos` a cualquiera que se ponga como dueño: si el
    borrado del anterior falló, el nuevo tiene que poder pisarlo.
  - El invitado no se registra: no tiene uid de Firebase.
- **Con la app abierta** Android no muestra el push. Lo muestra
  `AtencionMensajesPush` como notificación local. Las donaciones no, porque
  con la app abierta ya las avisa `AvisoDonaciones` y saldrían dos veces.
- **Con la app en segundo plano o cerrada** el sistema muestra el push solo,
  en el canal que diga el mensaje (por defecto `avisos_push`). No hay handler
  de segundo plano en Dart.
- **Toques.** El toque de un push lleva a la misma pantalla que el de una
  notificación local (`FuenteToquesCombinada` + `AtencionToques`).

## Contrato del mensaje (para la fase 2)

```js
// Cloud Functions, firebase-admin 14+.
await getMessaging().send({
  fid: '<id del documento en dispositivos>',
  notification: { title: 'Recibiste una donación', body: 'Ana te donó $500' },
  data: { destino: 'ventas' },
  android: { notification: { channelId: 'donaciones_recibidas' } },
});
```

- `data.destino`: el nombre de un `DestinoAviso`
  (`lib/services/toques_notificaciones.dart`): `ventas`, `comprarEntrada`,
  `entradas` o `reproductor`. Uno desconocido se ignora.
- `channelId`: `donaciones_recibidas`, `novedades_conciertos` o `avisos_push`.
  La app los crea al arrancar (`crearCanalesPush`). Sin `channelId` va a
  `avisos_push`.
- Cuando FCM responde `messaging/installation-id-not-registered`, el
  dispositivo se dio de baja: hay que borrar su documento.

## Fase 2: aviso de donación (`functions/`)

`avisarDonacion` (`functions/index.js`) se dispara cuando se crea un
documento en `movimientos`. Si es una donación (`tipo: 'donacion'`) con
`artistaId` y un monto válido, busca en `dispositivos` los de ese
`artistaId` y les manda el push del contrato de arriba, con el mismo texto
que el aviso local ("Pedro te donó $1.500"). Si FCM dice que un FID está
dado de baja, borra su documento. Las ventas y los documentos viejos sin
`artistaId` se ignoran.

La lógica sin Firebase está en `functions/aviso.js`, con tests en
`functions/test/`. Si cambia el texto de `textoDonacionRecibida` o
`formatearPrecio` en la app, hay que cambiarlo también ahí.

### Probarla sin publicar nada

```sh
cd functions && npm install && npm test   # lógica (también corre en el CI)

# La función entera, con Firestore y Functions emulados. El proyecto demo-*
# no toca nada real. FCM no tiene emulador: el envío falla con
# app/invalid-credential, pero se ve en el log a cuántos dispositivos iba.
npx firebase-tools emulators:start --project demo-streamtunes --only functions,firestore
```

Con los emuladores corriendo, crear en la interfaz (http://localhost:4000)
un documento en `dispositivos` con `artistaId` y después una donación en
`movimientos` para ese artista.

### Publicarla (cuando el proyecto esté en Blaze)

1. Pasar el proyecto al plan Blaze y poner una alerta de presupuesto baja
   (Google Cloud → Facturación → Presupuestos y alertas). La función tiene un
   tope de 10 instancias.
2. Revisar la región: `REGION` en `functions/index.js` tiene que ser la
   ubicación de la base de Firestore (consola → Firestore). Si no coincide,
   el deploy falla.
3. Publicar **solo las funciones**:
   `npx firebase-tools deploy --only functions`. Un `deploy` sin `--only`
   también publicaría `firestore.rules`, que hay que revisar aparte (ver
   "Reglas").
4. Probar con una donación real a un artista con la app en segundo plano.
   Los logs están en la consola → Functions → Registros.

### Riesgo conocido

Las donaciones las escribe la app del fan, y las reglas de hoy dejan crear
cualquier documento en `movimientos` con sesión. Alguien podría crear
donaciones falsas y mandarle avisos a un artista. Ya pasaba con el aviso
local; endurecer las reglas de `movimientos` (por ejemplo,
`usuarioId == request.auth.uid`) queda pendiente.

## Colección `dispositivos`

Un documento por FID:

| Campo | Qué es |
|---|---|
| `uid` | Usuario de Firebase Auth dueño del dispositivo |
| `artistaId` | Id del artista si la sesión es de artista; si no, `null`. Las donaciones se buscan por este campo, porque el id del artista no siempre es el uid |
| `plataforma` | `android` |
| `actualizado` | Última vez que se guardó |

## Reglas

**Hay que publicar `firestore.rules` antes de que esta versión llegue a los
usuarios.** Con las reglas de hoy (lectura pública) cualquiera podría leer
los FIDs y saber qué uid es de qué artista.

1. Comparar `firestore.rules` con las reglas de la consola (Firestore →
   Reglas). Si la consola tiene reglas que el archivo no tiene (por ejemplo,
   de las colecciones del Compañero 2), agregarlas al archivo.
2. Publicarlas desde la consola (copiar y pegar), o con la CLI:
   `firebase deploy --only firestore:rules`.

La regla general excluye `dispositivos` a propósito: en Firestore las reglas
se suman, y una regla que deje leer todo anula cualquier restricción más
específica.

## Cómo probarlo

1. Publicar las reglas (arriba).
2. Instalar la app en un teléfono o emulador **con Google Play**:
   `flutter run -d <id>`.
3. Iniciar sesión (no como invitado) y activar las notificaciones en
   Configuración.
4. En la consola de Firestore debería aparecer el documento en
   `dispositivos`.
5. Mandar un mensaje de prueba: consola de Firebase → Messaging → *New
   campaign* → *Notifications*. Como destino, la app Android. En *Additional
   options → Custom data* agregar `destino` = `comprarEntrada`.
6. Probar con la app abierta, en segundo plano y cerrada. Al tocar el aviso
   tiene que abrir "Comprar entrada".
7. Cerrar sesión: el documento de `dispositivos` tiene que desaparecer.
