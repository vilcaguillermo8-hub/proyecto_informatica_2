/*
  Programa principal del Arduino UNO (equivale al main() de un programa en C).
 
  Responsabilidad UNICA: crear los objetos de cada modulo y coordinar el ciclo
      medir -> calcular -> decidir -> comunicar.
  No hace cuentas, no toca pines directamente ni arma texto: todo eso esta en
  los modulos (Sensores, Aerogenerador, MaquinaEstados, ComunicacionSerie).
 
  Archivos del proyecto (todos en esta misma carpeta):
    Config.h                    pines, constantes y umbrales
    Sensores.h / .cpp           lectura de tension, viento y ambiente
    Aerogenerador.h / .cpp      corriente y potencia
    MaquinaEstados.h / .cpp     estados y LEDs
    ComunicacionSerie.h / .cpp  trama hacia Processing y ordenes de vuelta
    SensorAmbiente.cpp          Mide el viento y la temperatura
    Pantalla.h / .cpp           pantalla OLED (resumen, grafico y mensaje)
  */

// Las comillas indican "archivo de este proyecto" (los <...> son librerias instaladas).
#include "Config.h"
#include "Sensores.h"
#include "Aerogenerador.h"
#include "MaquinaEstados.h"
#include "ComunicacionSerie.h"
#include "Pantalla.h"

// Objetos globales: uno por modulo. Reciben sus pines y constantes de Config.h.
// los objetos globales se construyen ANTES de que Arduino se inicialice,
// por eso sus constructores solo guardan datos. Lo que toca hardware (pinMode,
// Serial, sensores) se hace en iniciar(), que se llama desde setup().

SensorTension     sensorTension(PIN_TENSION, FACTOR_DIVISOR);
SensorViento      sensorViento(PIN_VIENTO, VIENTO_MAX_MS);
SensorAmbiente    sensorAmbiente(PIN_DHT, TIPO_DHT);
Aerogenerador     aerogenerador(RESISTENCIA_CARGA_OHM);
MaquinaEstados    maquina(PIN_LED_VERDE, PIN_LED_AMARILLO, PIN_LED_ROJO);
ComunicacionSerie comunicacion(BAUDIOS_SERIE);
Pantalla          pantalla(PANTALLA_DIRECCION_I2C);

unsigned long ultimoEnvioMs = 0UL;   // instante de la ultima trama enviada
unsigned long ultimaEnergiaMs = 0UL;   // instante de la ultima suma de energia
float tensionFiltradaV = 0.0;   // tension suavizada para decidir el estado

// Prototipos de las funciones de este archivo 
void actualizarPlanta();
void acumularEnergia(unsigned long ahora);
void atenderOrdenes();
Medicion armarMedicion();

/*
  Prepara cada modulo. Se ejecuta una sola vez al encender o resetear el Arduino.
 */
void setup() {
  comunicacion.iniciar();
  sensorAmbiente.iniciar();
  maquina.iniciar();
 Serial.print(F("Libre antes: "));
Serial.println(memoriaLibre());
bool oledOk = pantalla.iniciar();
Serial.println(oledOk ? F("OLED: OK") : F("OLED: NO INICIO"));
Serial.print(F("Libre despues: "));
Serial.println(memoriaLibre());
}

/*
  Ciclo principal. Se repite sin parar y NUNCA se bloquea (no hay delay()):
  asi las ordenes de Processing y el estado se atienden en todo momento.
 */
void loop() {
  unsigned long ahora = millis();     // milisegundos desde que encendio

  sensorAmbiente.actualizar();        // lee el DHT22 solo si ya pasaron 2 s
  atenderOrdenes();                   // revisa si Processing mando algo
  actualizarPlanta();                 // mide, calcula y decide
  acumularEnergia(ahora);             // suma la energia cada PERIODO_ENERGIA_MS
  pantalla.actualizar(ahora, armarMedicion());   // redibuja la OLED cada PERIODO_PANTALLA_MS

  // Cada PERIODO_ENVIO_MS se manda una trama. Se compara contra la diferencia
  // (ahora - ultimo) y no contra un instante fijo: asi funciona aunque millis()
  // se reinicie al llegar a su maximo (~49 dias).
  if (ahora - ultimoEnvioMs >= PERIODO_ENVIO_MS) {
    Serial.print(F("LIBRE:")); Serial.println(memoriaLibre());
    ultimoEnvioMs = ahora;
    comunicacion.enviarTrama(armarMedicion());
  }
}

/*
  Lee tension y viento, calcula con el aerogenerador y deja que la maquina de
  estados decida. Entrada: ninguna. Salida: ninguna (actualiza los objetos globales).
 */
void actualizarPlanta() {
float tensionMedidaV = sensorTension.leerVoltios();
// Filtro exponencial: cada vuelta toma 5 % de la lectura nueva y 95 % de lo anterior.
tensionFiltradaV += 0.05 * (tensionMedidaV - tensionFiltradaV);
float vientoMs = sensorViento.leerMetrosPorSegundo();

aerogenerador.actualizar(tensionFiltradaV, vientoMs);
 maquina.actualizar(aerogenerador.obtenerTension(),
                     sensorAmbiente.obtenerTemperatura());
}

/*
    Suma la energia entregada a la carga. Se hace una vez cada PERIODO_ENERGIA_MS
    (y no en cada vuelta de loop) para que cada suma sea de un valor razonable:
    sumar miles de cantidades minusculas por segundo pierde precision en un float.
    param ahora  milisegundos actuales (millis()).
 */
void acumularEnergia(unsigned long ahora) {
  unsigned long transcurrido = ahora - ultimaEnergiaMs;

  if (transcurrido >= PERIODO_ENERGIA_MS) {
    aerogenerador.acumularEnergia(transcurrido);   // se pasa el tiempo REAL transcurrido
    ultimaEnergiaMs = ahora;
  }
}
/*
  Atiende las ordenes que llegaron desde Processing y contesta cada una:
  ACK:<orden> si se aplico, ERR:<orden> si no se pudo.
    CMD:UMBRAL=<V>   cambia el umbral de derivacion
    CMD:RESET        ESPERA, umbral original, sin paro y energia en cero
    CMD:PARO         fuerza PROTECCION (LED rojo)
    CMD:REARME       sale del paro
    CMD:MENSAJE=txt  muestra el texto en la OLED (y pasa a esa pagina)
    CMD:PAGINA=n     elige la pagina de la OLED (0, 1 o 2)
 */
void atenderOrdenes() {
  Orden orden;   // se completa dentro de leerOrden (paso por referencia)

    while (comunicacion.leerOrden(orden)) {
    switch (orden.tipo) {
      case ORDEN_UMBRAL:
        if (maquina.establecerUmbralDerivacion(orden.valor)) {
          comunicacion.enviarAck(F("UMBRAL"));
        } else {
          comunicacion.enviarError(F("UMBRAL"));   // valor fuera de rango
        }
        break;

      case ORDEN_RESET:
        maquina.reiniciar();
        aerogenerador.reiniciarEnergia();
        comunicacion.enviarAck(F("RESET"));
        break;

      case ORDEN_PARO:
        maquina.activarParo();
        comunicacion.enviarAck(F("PARO"));
        break;

      case ORDEN_REARME:
        maquina.quitarParo();
        comunicacion.enviarAck(F("REARME"));
        break;

      case ORDEN_MENSAJE:
        pantalla.establecerMensaje(orden.texto);
        pantalla.establecerPagina(PAGINA_MENSAJE);   // para que se vea enseguida
        comunicacion.enviarAck(F("MENSAJE"));
        break;

      case ORDEN_PAGINA:
        // Solo se acepta un entero: "1.5" se rechaza en vez de truncarlo a 1 sin avisar.
        if (orden.valor == (int) orden.valor && pantalla.establecerPagina((int) orden.valor)) {
          comunicacion.enviarAck(F("PAGINA"));
        } else {
          comunicacion.enviarError(F("PAGINA"));   // numero de pagina inexistente
        }
        break;

      case ORDEN_INVALIDA:
        comunicacion.enviarError(F("ORDEN"));
        break;

      case ORDEN_NINGUNA:
        break;   // no ocurre: leerOrden solo devuelve true con una orden; se lista para cubrir el enum
    }
  }
}

/*
  Junta todos los valores actuales en una Medicion lista para enviar.
  return medicion con humedad, viento, potencia, temperatura, tension, corriente,
         energia, umbral, estado y paro
 */
Medicion armarMedicion() {
  Medicion medicion = {};   // todos los campos arrancan en 0

  medicion.humedad     = sensorAmbiente.obtenerHumedad();
  medicion.viento      = aerogenerador.obtenerViento();
  medicion.potenciaMw  = aerogenerador.obtenerPotencia();
  medicion.temperatura = sensorAmbiente.obtenerTemperatura();
  medicion.tensionV    = aerogenerador.obtenerTension();
  medicion.corrienteMa = aerogenerador.obtenerCorriente();
  medicion.energiaMwh  = aerogenerador.obtenerEnergia();
  medicion.umbralV     = maquina.obtenerUmbralDerivacion();
  medicion.estado      = (int) maquina.obtenerEstado();
  medicion.paro        = maquina.estaEnParo() ? 1 : 0;

  return medicion;
}

// Para medir la memoria de la RAM. Temporal: bytes libres entre el heap y la pila (stack)
int memoriaLibre() {
  extern int __heap_start, *__brkval;
  int v;
  return (int) &v - (__brkval == 0 ? (int) &__heap_start : (int) __brkval);
}