/*
 Implementacion de la comunicacion con Processing (declarada en
 ComunicacionSerie.h): envia la trama de datos, lee las ordenes y
 responde con ACK/ERR.

 Todo el texto se arma con un arreglo fijo de caracteres y Serial.print, sin
 la clase String (en el UNO fragmenta los 2 KB de RAM).
 */

#include <Arduino.h>
#include <stdlib.h>       // strtod: convierte texto a numero y avisa si no pudo
#include <string.h>       // strncpy
#include <avr/pgmspace.h>  // PROGMEM, strncmp_P, strcmp_P, strlen_P: textos en flash
#include "ComunicacionSerie.h"

// Textos de las ordenes. PROGMEM los deja en la memoria flash y no en la RAM
// (en el UNO la RAM son solo 2 KB y la OLED necesita 1 KB para ella sola).
// Por eso se comparan con las versiones "_P" de las funciones de texto.
static const char PREFIJO_CMD[]   PROGMEM = "CMD:";
static const char TEXTO_UMBRAL[]  PROGMEM = "CMD:UMBRAL=";
static const char TEXTO_RESET[]   PROGMEM = "CMD:RESET";
static const char TEXTO_PARO[]    PROGMEM = "CMD:PARO";
static const char TEXTO_REARME[]  PROGMEM = "CMD:REARME";
static const char TEXTO_MENSAJE[] PROGMEM = "CMD:MENSAJE=";
static const char TEXTO_PAGINA[]  PROGMEM = "CMD:PAGINA=";

/*
Indica si `linea` empieza con `prefijo`.
param linea    texto terminado en '\0'.
param prefijo  texto en flash (PROGMEM) que se busca al principio.
return true si coinciden los primeros caracteres.
 */
static bool empiezaCon(const char *linea, const char *prefijo) {
  return strncmp_P(linea, prefijo, strlen_P(prefijo)) == 0;   // prefijo esta en flash
}

/*
Lee un numero que sigue a un prefijo, por ejemplo el 3.5 de "CMD:UMBRAL=3.5".
param texto   parte de la linea donde deberia empezar el numero.
param valor   se completa con el numero leido.
return true si habia un numero valido y NADA mas despues; false si no.
 */
static bool leerNumero(const char *texto, float &valor) {
  char *finNumero;                                   // strtod deja aca donde dejo de leer
  float leido = (float) strtod(texto, &finNumero);

  // Si no leyo ningun caracter ("abc") o sobra texto ("3.5xyz") el numero no es valido.
  if (finNumero == texto || *finNumero != '\0') {
    return false;
  }
  valor = leido;
  return true;
}

/*
Traduce una linea de texto a una Orden.
param linea  texto terminado en '\0' (sin el salto de linea).
param orden  se completa siempre que la linea empiece con "CMD:".
return true si la linea era un comando (valido o no: ver ORDEN_INVALIDA);
       false si ni siquiera empezaba con "CMD:" (por ejemplo ruido), y se ignora.
 */
static bool interpretarLinea(const char *linea, Orden &orden) {
  if (!empiezaCon(linea, PREFIJO_CMD)) {
    return false;
  }

  // Se parte de "orden invalida": solo se cambia si se entiende la linea.
  orden.tipo = ORDEN_INVALIDA;
  orden.valor = 0.0;
  orden.texto[0] = '\0';

  if (empiezaCon(linea, TEXTO_UMBRAL)) {
    float valor;
    if (leerNumero(linea + strlen_P(TEXTO_UMBRAL), valor)) {   // aritmetica de punteros: salta el texto
      orden.tipo = ORDEN_UMBRAL;
      orden.valor = valor;
    }
  } else if (strcmp_P(linea, TEXTO_RESET) == 0) {              // sin parametros: debe coincidir exacto
    orden.tipo = ORDEN_RESET;
  } else if (strcmp_P(linea, TEXTO_PARO) == 0) {
    orden.tipo = ORDEN_PARO;
  } else if (strcmp_P(linea, TEXTO_REARME) == 0) {
    orden.tipo = ORDEN_REARME;
  } else if (empiezaCon(linea, TEXTO_PAGINA)) {
    float valor;
    if (leerNumero(linea + strlen_P(TEXTO_PAGINA), valor)) {
      orden.tipo = ORDEN_PAGINA;
      orden.valor = valor;
    }
  } else if (empiezaCon(linea, TEXTO_MENSAJE)) {
    const char *mensaje = linea + strlen_P(TEXTO_MENSAJE);
    // Se copia como maximo TAMANO_MENSAJE - 1 caracteres y se cierra a mano con '\0',
    // porque strncpy NO agrega el '\0' si el texto es mas largo que el limite.
    strncpy(orden.texto, mensaje, TAMANO_MENSAJE - 1);
    orden.texto[TAMANO_MENSAJE - 1] = '\0';
    orden.tipo = ORDEN_MENSAJE;
  }

  return true;
}

// Constructor: solo guarda datos.
ComunicacionSerie::ComunicacionSerie(long baudios) {
  _baudios = baudios;
  _largo = 0;
  _linea[0] = '\0';
}

// iniciar(): abre el puerto. Se llama UNA vez desde setup().
void ComunicacionSerie::iniciar() {
  Serial.begin(_baudios);
}

// enviarTrama(): escribe la linea de datos, por ejemplo
//     HUM:48;VTO:8.5;POT:250;TMP:24;V:5.0;I:50;EST:1;ENE:4.17;UMB:4.0;PAR:0
// Serial.print(valor, n) imprime el numero con n decimales.
// F("...") deja el texto en la memoria de programa (flash) y no en la RAM.
void ComunicacionSerie::enviarTrama(const Medicion &medicion) {
  Serial.print(F("HUM:"));
  Serial.print(medicion.humedad, 0);
  Serial.print(F(";VTO:"));
  Serial.print(medicion.viento, 1);
  Serial.print(F(";POT:"));
  Serial.print(medicion.potenciaMw, 0);
  Serial.print(F(";TMP:"));
  Serial.print(medicion.temperatura, 0);
  Serial.print(F(";V:"));
  Serial.print(medicion.tensionV, 1);
  Serial.print(F(";I:"));
  Serial.print(medicion.corrienteMa, 0);
  Serial.print(F(";EST:"));
  Serial.print(medicion.estado);
  Serial.print(F(";ENE:"));
  Serial.print(medicion.energiaMwh, 2);
  Serial.print(F(";UMB:"));
  Serial.print(medicion.umbralV, 1);
  Serial.print(F(";PAR:"));
  Serial.print(medicion.paro);
  Serial.print(F(";PPR:"));
  Serial.print(medicion.potenciaProteccionMw, 1);
  Serial.println();                       // el salto de linea marca el fin de la trama
}

// leerOrden(): lee caracter por caracter lo que haya llegado y, al completarse
// una linea, la interpreta. Nunca espera: si no hay nada, devuelve false.
bool ComunicacionSerie::leerOrden(Orden &orden) {
  while (Serial.available() > 0) {
    char c = (char) Serial.read();

    if (c == '\r') {
      continue;                           // Windows agrega '\r' antes del '\n': se ignora
    }

    if (c == '\n') {                      // fin de linea: ya se puede interpretar
      int largoRecibido = _largo;
      _largo = 0;                         // se deja listo para la proxima linea

      if (largoRecibido >= TAMANO_LINEA) {
        // La linea no entro en el arreglo: era un comando mal formado o ruido.
        orden.tipo = ORDEN_INVALIDA;
        orden.valor = 0.0;
        orden.texto[0] = '\0';
        return true;
      }

      if (largoRecibido > 0) {
        _linea[largoRecibido] = '\0';     // cierra el texto, como exige el lenguaje C
        if (interpretarLinea(_linea, orden)) {
          return true;                    // lo que falte queda para la proxima llamada
        }
      }
      continue;                           // linea vacia o sin "CMD:": se sigue leyendo
    }

    if (_largo < TAMANO_LINEA - 1) {
      _linea[_largo] = c;                 // se guarda el caracter
      _largo++;
    } else {
      _largo = TAMANO_LINEA;              // no entra: se marca "linea demasiado larga"
    }
  }

  return false;
}

// enviarAck(): confirma que la orden se aplico. F() llega como puntero a flash.
void ComunicacionSerie::enviarAck(const __FlashStringHelper *orden) {
  Serial.print(F("ACK:"));
  Serial.println(orden);
}

// enviarError(): avisa que la orden no se pudo aplicar.
void ComunicacionSerie::enviarError(const __FlashStringHelper *orden) {
  Serial.print(F("ERR:"));
  Serial.println(orden);
}
