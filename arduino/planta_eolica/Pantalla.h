/*
  CONTRATO de la pantalla OLED (la logica esta en Pantalla.cpp).

  La OLED es un modulo SSD1306 de 128 x 64 pixeles que se conecta por I2C:
      VCC -> 5V (o 3.3V)     GND -> GND     SDA -> A4     SCL -> A5

  La clase muestra tres paginas, que se cambian con CMD:PAGINA=n desde Processing:
      0  resumen: estado, tension, corriente, potencia, energia, viento, temperatura
      1  grafico de la tension de los ultimos 64 segundos
      2  mensaje de texto que mando Processing (CMD:MENSAJE=...)

  Como el resto de las clases (ver SensorAmbiente), el constructor solo guarda
  datos y todo lo que toca hardware se hace en iniciar().
 */

#ifndef PANTALLA_H
#define PANTALLA_H

#include <Arduino.h>
#include "ComunicacionSerie.h"   // de ahi sale el struct Medicion
#include "Config.h"              // MUESTRAS_HISTORIAL (largo del arreglo del grafico)

// Declaracion adelantada: el .h no necesita la libreria de Adafruit completa,
// solo saber que la clase existe. El #include real va en Pantalla.cpp.
class Adafruit_SSD1306;

// Paginas disponibles.
enum PaginaPantalla {
  PAGINA_RESUMEN = 0,
  PAGINA_GRAFICO = 1,
  PAGINA_MENSAJE = 2,
  CANTIDAD_PAGINAS = 3
};

class Pantalla {
  public:
    /*
      param direccionI2C  direccion del modulo (casi siempre 0x3C; algunos usan 0x3D).
     */
    Pantalla(uint8_t direccionI2C);

    /*
      Verifica que la OLED responda en el bus I2C y la inicializa.
      Se llama UNA vez desde setup().
      return true si la pantalla esta lista; false si no hay OLED conectada.
             En ese caso el resto de los metodos no hacen nada y el programa
             sigue funcionando sin pantalla.
     */
    bool iniciar();

    /*
      Guarda una muestra de tension para el grafico (una por PERIODO_HISTORIAL_MS)
      y redibuja la pantalla (una vez por PERIODO_PANTALLA_MS). No bloquea:
      si todavia no toca, vuelve de inmediato.
      param ahora      milisegundos actuales (millis()).
      param medicion   valores actuales de la planta.
     */
    void actualizar(unsigned long ahora, const Medicion &medicion);

    /*
      Cambia la pagina visible (orden CMD:PAGINA=n).
      param pagina  numero de 0 a CANTIDAD_PAGINAS - 1.
      return true si se aplico; false si el numero esta fuera de rango.
     */
    bool establecerPagina(int pagina);

    /*
      Guarda el texto de la pagina de mensaje (orden CMD:MENSAJE=...).
      param texto  texto terminado en '\0'; se copia (maximo TAMANO_MENSAJE - 1 caracteres).
     */
    void establecerMensaje(const char *texto);

    // return true si la OLED se encontro y se inicializo.
    bool estaDisponible();

    // return numero de la pagina visible.
    int obtenerPagina();

  private:
    void dibujarResumen(const Medicion &medicion);
    void dibujarGrafico(const Medicion &medicion);
    void dibujarMensaje();
    void guardarMuestra(float tensionV);

    uint8_t _direccion;
    Adafruit_SSD1306 *_pantalla;                 // se crea en iniciar() (NULL si no hay OLED)
    int _pagina;
    char _mensaje[TAMANO_MENSAJE];
    uint8_t _historial[MUESTRAS_HISTORIAL];   // tension escalada a 0..255 (1 byte por muestra)
    int _cabeza;                                 // donde se escribe la proxima muestra
    int _cantidad;                               // cuantas muestras validas hay (0..MUESTRAS_HISTORIAL)
    unsigned long _ultimoDibujoMs;
    unsigned long _ultimaMuestraMs;
};

#endif
