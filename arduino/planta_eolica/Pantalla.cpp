/*
  Implementacion de la pantalla OLED (declarada en Pantalla.h).

  Usa las librerias "Adafruit SSD1306" y "Adafruit GFX" (se instalan desde
  Herramientas > Administrar bibliotecas). La libreria dibuja en un buffer de
  1024 bytes de RAM y recien display() lo envia a la pantalla (~25 ms).
  Por eso se redibuja solo cada PERIODO_PANTALLA_MS y nunca en cada vuelta.
 */

#include <Arduino.h>
#include <Wire.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SSD1306.h>
#include <string.h>
#include "Pantalla.h"
#include "Config.h"
#include "MaquinaEstados.h"

// Constantes internas de este archivo.
static const float TENSION_ESCALA_V = 10.0;   // el grafico representa de 0 a 10 V
static const int   ALTO_CABECERA_PX = 12;     // franja de arriba reservada al titulo
static const int   ANCHO_MUESTRA_PX = PANTALLA_ANCHO_PX / MUESTRAS_HISTORIAL;   // 128 / 16 = 8 px por muestra

/*
  Nombre del estado para mostrar en pantalla.
  param estado  numero de estado (0 a 3, el mismo que viaja en la trama EST:n).
  return texto guardado en flash (F()), de 10 caracteres como maximo.
 */
static const __FlashStringHelper *nombreEstado(int estado) {
  switch (estado) {
    case ESTADO_ESPERA:     return F("ESPERA");
    case ESTADO_GENERANDO:  return F("GENERANDO");
    case ESTADO_DERIVACION: return F("DERIVACION");
    case ESTADO_PROTECCION: return F("PROTECCION");
  }
  return F("?");
}

// Constructor: SOLO guarda datos. No toca el hardware (ver iniciar()).
Pantalla::Pantalla(uint8_t direccionI2C) {
  _direccion = direccionI2C;
  _pantalla = NULL;                 // el objeto de la libreria se crea en iniciar()
  _pagina = PAGINA_RESUMEN;
  _mensaje[0] = '\0';
  _cabeza = 0;
  _cantidad = 0;
  _ultimoDibujoMs = 0;
  _ultimaMuestraMs = 0;
  for (int i = 0; i < MUESTRAS_HISTORIAL; i++) {
    _historial[i] = 0;
  }
}

// iniciar(): se llama UNA vez desde setup().
bool Pantalla::iniciar() {
  Wire.begin();
#ifdef WIRE_HAS_TIMEOUT
  // Si el bus I2C se cuelga (por ejemplo un cable flojo), se corta a los 25 ms
  // en vez de esperar para siempre; asi el resto del programa sigue andando
  Wire.setWireTimeout(25000, true);
#endif

  // begin() de la libreria NO avisa si la pantalla no esta conectada, asi que
  // se la "llama" antes: endTransmission() devuelve 0 solo si alguien contesto.
  Wire.beginTransmission(_direccion);
  if (Wire.endTransmission() != 0) {
    return false;                   // no hay OLED: no se reserva memoria para el buffer
  }

  if (_pantalla == NULL) {          // evita crearlo dos veces
    _pantalla = new Adafruit_SSD1306(PANTALLA_ANCHO_PX, PANTALLA_ALTO_PX, &Wire, -1);   // -1: sin pin de reset
  }

  if (!_pantalla->begin(SSD1306_SWITCHCAPVCC, _direccion)) {
    delete _pantalla;               // no hubo RAM para el buffer
    _pantalla = NULL;
    return false;
  }

  Wire.setClock(400000);            // I2C rapido: display() tarda ~25 ms en vez de ~100 ms
  _pantalla->setTextColor(SSD1306_WHITE);
  _pantalla->clearDisplay();
  _pantalla->display();
  return true;
}

bool Pantalla::estaDisponible() {
  return _pantalla != NULL;
}

int Pantalla::obtenerPagina() {
  return _pagina;
}

// establecerPagina(): atiende CMD:PAGINA desde Processing.
bool Pantalla::establecerPagina(int pagina) {
  if (pagina < 0 || pagina >= CANTIDAD_PAGINAS) {
    return false;
  }
  _pagina = pagina;
  _ultimoDibujoMs = 0;              // fuerza que se redibuje en la proxima vuelta
  return true;
}

// establecerMensaje(): atiende CMD:MENSAJE desde Processing.
void Pantalla::establecerMensaje(const char *texto) {
  strncpy(_mensaje, texto, TAMANO_MENSAJE - 1);
  _mensaje[TAMANO_MENSAJE - 1] = '\0';   // strncpy no cierra el texto si no entra
}

/*
  Guarda una tension en el arreglo circular del grafico.
  Un arreglo circular reutiliza siempre el mismo espacio: cuando se llena, la
  muestra nueva pisa a la mas vieja (la "cabeza" avanza y da la vuelta).
  param tensionV  tension en V; se escala a 0..255 para ocupar 1 byte.
 */
void Pantalla::guardarMuestra(float tensionV) {
  float escalada = tensionV / TENSION_ESCALA_V * 255.0;
  if (escalada < 0.0) escalada = 0.0;
  if (escalada > 255.0) escalada = 255.0;

  _historial[_cabeza] = (uint8_t) escalada;
  _cabeza = (_cabeza + 1) % MUESTRAS_HISTORIAL;   // % hace que vuelva a 0 al llegar al final
  if (_cantidad < MUESTRAS_HISTORIAL) {
    _cantidad++;
  }
}

// actualizar(): se llama en CADA vuelta de loop(). No bloquea.
void Pantalla::actualizar(unsigned long ahora, const Medicion &medicion) {
  if (_pantalla == NULL) {
    return;                         // sin OLED no hay nada que hacer
  }

  if (ahora - _ultimaMuestraMs >= PERIODO_HISTORIAL_MS) {
    _ultimaMuestraMs = ahora;
    guardarMuestra(medicion.tensionV);
  }

  if (ahora - _ultimoDibujoMs < PERIODO_PANTALLA_MS) {
    return;                         // todavia no toca redibujar
  }
  _ultimoDibujoMs = ahora;

  _pantalla->clearDisplay();        // borra el BUFFER (la pantalla fisica no cambia todavia)
  _pantalla->setTextSize(1);
  _pantalla->setCursor(0, 0);

  switch (_pagina) {
    case PAGINA_RESUMEN: dibujarResumen(medicion); break;
    case PAGINA_GRAFICO: dibujarGrafico(medicion); break;
    case PAGINA_MENSAJE: dibujarMensaje();         break;
  }

  _pantalla->display();             // envia el buffer a la pantalla
}

// Pagina 0: texto chico, una magnitud por renglon (21 caracteres por renglon).
void Pantalla::dibujarResumen(const Medicion &medicion) {
  _pantalla->println(nombreEstado(medicion.estado));

  _pantalla->print(F("V:"));
  _pantalla->print(medicion.tensionV, 1);
  _pantalla->print(F("V I:"));
  _pantalla->print(medicion.corrienteMa, 0);
  _pantalla->println(F("mA"));

  _pantalla->print(F("P:"));
  _pantalla->print(medicion.potenciaMw, 0);
  _pantalla->print(F("mW E:"));
  _pantalla->print(medicion.energiaMwh, 2);
  _pantalla->println(F("mWh"));

  _pantalla->print(F("Viento:"));
  _pantalla->print(medicion.viento, 1);
  _pantalla->println(F(" m/s"));

  _pantalla->print(F("T:"));
  _pantalla->print(medicion.temperatura, 0);
  _pantalla->print(F("C H:"));
  _pantalla->print(medicion.humedad, 0);
  _pantalla->println(F("%"));

  _pantalla->print(F("Umbral:"));
  _pantalla->print(medicion.umbralV, 1);
  _pantalla->println(F("V"));

  if (medicion.paro == 1) {
    _pantalla->println(F("** PARO MANUAL **"));
  }
}

// Pagina 1: grafico de la tension. Cada muestra es una barra de 2 px de ancho.
void Pantalla::dibujarGrafico(const Medicion &medicion) {
  _pantalla->print(F("V "));
  _pantalla->print((int) (MUESTRAS_HISTORIAL * PERIODO_HISTORIAL_MS / 1000UL));   // segundos que abarca el grafico
  _pantalla->print(F("s "));
  _pantalla->print(medicion.tensionV, 1);
  _pantalla->print(F("V"));

  const int altoGrafico = PANTALLA_ALTO_PX - ALTO_CABECERA_PX;

  // Linea punteada a la altura del umbral de derivacion.
  int yUmbral = PANTALLA_ALTO_PX - 1 - (int) (medicion.umbralV / TENSION_ESCALA_V * altoGrafico);
  for (int x = 0; x < PANTALLA_ANCHO_PX; x += 4) {
    _pantalla->drawPixel(x, yUmbral, SSD1306_WHITE);
  }

  // La muestra mas vieja esta en _cabeza (cuando el arreglo esta lleno) o en 0 (si no).
  int inicio = (_cantidad < MUESTRAS_HISTORIAL) ? 0 : _cabeza;
  for (int i = 0; i < _cantidad; i++) {
    int indice = (inicio + i) % MUESTRAS_HISTORIAL;
    int alto = (int) ((long) _historial[indice] * altoGrafico / 255);
    if (alto > 0) {
      _pantalla->fillRect(i * ANCHO_MUESTRA_PX, PANTALLA_ALTO_PX - alto, ANCHO_MUESTRA_PX, alto, SSD1306_WHITE);
    }
  }
}

// Pagina 2: el texto que mando Processing, en letra grande (10 caracteres por renglon).
void Pantalla::dibujarMensaje() {
  _pantalla->println(F("MENSAJE"));
  _pantalla->setTextSize(2);
  _pantalla->setCursor(0, ALTO_CABECERA_PX);
  if (_mensaje[0] == '\0') {
    _pantalla->print(F("(vacio)"));
  } else {
    _pantalla->print(_mensaje);
  }
}