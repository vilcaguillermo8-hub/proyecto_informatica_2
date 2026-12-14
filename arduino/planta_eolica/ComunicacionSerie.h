/*
  CONTRATO de la comunicacion con Processing (logica en ComunicacionSerie.cpp).

  Arduino -> PC  (una linea por segundo, la TRAMA de datos):
      HUM:48;VTO:8.5;POT:250;TMP:24;V:5.0;I:50;EST:1;ENE:4.17;UMB:4.0;PAR:0
    ENE = energia acumulada en mWh, con 2 decimales
    UMB = umbral de derivacion que esta usando el Arduino, en voltios
    PAR = 1 si la planta esta en paro (orden CMD:PARO), 0 si funciona normal

  PC -> Arduino  (una linea por orden):
      CMD:UMBRAL=3.5      cambia el umbral de derivacion, en voltios
      CMD:RESET           devuelve la planta a ESPERA, restaura el umbral, quita el paro y pone la energia en cero
      CMD:PARO            fuerza el estado PROTECCION (parada de emergencia)
      CMD:REARME          sale del paro y vuelve al control automatico
      CMD:MENSAJE=Hola    muestra ese texto en la pantalla OLED (hasta 21 caracteres)
      CMD:PAGINA=1        elige la pagina de la OLED: 0 resumen, 1 grafico, 2 mensaje

  Arduino -> PC  (una linea por CADA orden recibida, la CONFIRMACION):
      ACK:UMBRAL          la orden se aplico
      ERR:UMBRAL          la orden se entendio pero no se pudo aplicar (valor fuera de rango)
      ERR:ORDEN           la linea empezaba con CMD: pero no se reconocio o traia un valor invalido

  Buenas practicas aplicadas: se lee caracter por caracter sin bloquear y se
  usa un arreglo fijo de caracteres (no String), porque el UNO tiene solo 2 KB
  de RAM y String la fragmenta.
 */

#ifndef COMUNICACIONSERIE_H
#define COMUNICACIONSERIE_H

#include <Arduino.h>   // para __FlashStringHelper, el tipo que devuelve la macro F("...")

// Largo maximo del texto de CMD:MENSAJE. La pantalla muestra 21 caracteres por
// linea con el texto chico; el + 1 es el '\0' que cierra todo texto en C.
const int TAMANO_MENSAJE = 22;

/*
  Una medicion completa de la planta: se arma en el .ino y se pasa de una vez,
  en lugar de una funcion con diez parametros sueltos.
 */
struct Medicion {
  float humedad;       // %
  float viento;        // m/s
  float potenciaMw;    // mW
  float temperatura;   // grados Celsius
  float tensionV;      // V
  float corrienteMa;   // mA (calculada)
  float energiaMwh;    // mWh acumulados desde el inicio o el ultimo reset
  float umbralV;       // V, umbral de derivacion en uso
  int estado;          // 0 a 3, ver EstadoPlanta en MaquinaEstados.h
  int paro;            // 1 si la planta esta en paro, 0 si no
  float potenciaProteccionMw;   // mW que entrega la carga a la tension de proteccion (campo PPR)
};

/* Tipos de orden que puede mandar Processing. */
enum TipoOrden {
  ORDEN_NINGUNA  = 0,
  ORDEN_UMBRAL   = 1,
  ORDEN_RESET    = 2,
  ORDEN_PARO     = 3,
  ORDEN_REARME   = 4,
  ORDEN_MENSAJE  = 5,
  ORDEN_PAGINA   = 6,
  ORDEN_INVALIDA = 7    // empezaba con CMD: pero no se entendio
};

/*
  Una orden ya interpretada. `valor` se usa en ORDEN_UMBRAL y ORDEN_PAGINA;
  `texto` solo en ORDEN_MENSAJE.
 */
struct Orden {
  TipoOrden tipo;
  float valor;
  char texto[TAMANO_MENSAJE];
};

class ComunicacionSerie {
  public:
    /* param baudios  velocidad del puerto (debe coincidir con Processing). */
    ComunicacionSerie(long baudios);

    /* Abre el puerto serie. Se llama UNA vez desde setup(). */
    void iniciar();

    /*
      Arma la linea de texto con la medicion y la envia (termina con salto de linea).
      param medicion  datos a enviar.
     */
    void enviarTrama(const Medicion &medicion);

    /*
      Lee los caracteres que hayan llegado y, si completo una linea valida,
      la interpreta. No bloquea: si no hay nada, vuelve de inmediato.
      param orden  se completa con la orden recibida (paso por referencia).
      return true si llego una orden completa (puede ser ORDEN_INVALIDA); false en otro caso.
     */
    bool leerOrden(Orden &orden);

    /*
      Avisa a Processing que la orden se aplico: envia "ACK:<orden>".
      param orden  nombre de la orden, escrito con F("..."), por ejemplo F("PARO").
     */
    void enviarAck(const __FlashStringHelper *orden);

    /*
      Avisa a Processing que la orden NO se pudo aplicar: envia "ERR:<orden>".
      param orden  nombre de la orden, escrito con F("..."), por ejemplo F("UMBRAL").
     */
    void enviarError(const __FlashStringHelper *orden);

  private:
    static const int TAMANO_LINEA = 36;   // largo maximo de una orden (CMD:MENSAJE= + 21 caracteres = 33, entra)
    long _baudios;
    char _linea[TAMANO_LINEA];            // caracteres recibidos hasta el salto de linea
    int _largo;                           // cuantos caracteres hay en _linea
};

#endif
