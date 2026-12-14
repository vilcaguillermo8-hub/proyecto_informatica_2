/**
 * Configuracion.pde
 * Aca junto los valores que se usan en mas de un archivo
 */

// Nombre del sistema que se muestra en la cabecera
final String IDENTIFICADOR_SISTEMA = "AERO-01";

// Cuantos cuadros por segundo dibuja Processing
final int CUADROS_POR_SEGUNDO = 30;

// Cada cuantos cuadros tomo una lectura nueva
final int CUADROS_POR_LECTURA = 12;

// Velocidad del puerto serie, tiene que coincidir con Config.h de Arduino
final int BAUDIOS_SERIE = 9600;

// Dejalo vacio para probar los puertos en orden
// Si quieres elegir uno a mano, escribe su nombre, por ejemplo COM3
final String PUERTO_SERIE_FORZADO = "";

// Arduino envia una trama por segundo
// Si pasan tres segundos sin datos, vuelvo a la simulacion
final long TIEMPO_ESPERA_SERIE_MS = 3000L;

// Cuanto espero la respuesta ACK o ERR del Arduino a una orden
final long TIEMPO_ESPERA_ACK_MS = 2000L;

// Cuanto sube o baja el umbral de derivacion con los botones UMBRAL + y -
final float UMBRAL_PASO_V = 0.5;

// Largo maximo del mensaje para la OLED (el Arduino acepta 21 caracteres)
final int MAX_MENSAJE = 21;

// Los archivos que leo y escribo estan dentro de la carpeta data
final String RUTA_CONFIGURACION = "configuracion.txt";
final String RUTA_BITACORA = "bitacora.txt";

// Cuantos eventos puedo guardar como maximo
// Cuando se llena, la lista descarta el evento mas viejo
final int CAPACIDAD_MAXIMA_BITACORA = 60;

// Cuantas lineas del log se ven en la bitacora reducida
// Se deja espacio abajo para el grafico del estado general
final int MAX_EVENTOS_VISIBLES = 6;

// Cuantas muestras del estado general guarda el grafico de Euler
// Con 0.4 s por lectura se ven unos 19 segundos de historia
final int CANTIDAD_MUESTRAS_ESTADO = 48;

// Cuantas variables se monitorean: HUM, VTO, POT y TMP
final int CANTIDAD_VARIABLES = 4;

// Umbrales de potencia como fraccion de PPR: la potencia que entrega la carga a la
// tension de proteccion (V*V/R). El Arduino la informa en cada trama (campo PPR)
// Con la carga de 330 ohm, PPR vale 193.9 mW y salen los umbrales de siempre: 5, 150 y 190 mW
// Si cambia la carga, los umbrales se recalculan solos
final float POT_FRACCION_BAJO = 0.0257;          // debajo de esto casi no hay generacion
final float POT_FRACCION_NORMAL_ALTO = 0.774;    // arriba de esto ya se acerca a PROTECCION
final float POT_FRACCION_CRITICO_ALTO = 0.979;   // desde aca el Arduino esta por proteger
final float POT_FRACCION_MAXIMO = 1.65;          // tope del medidor de potencia

// Alto de la franja de abajo (estado del enlace y botones)
final float ALTO_PIE = 112.0;

// Los tres estados que puede tener una variable
// Los numeros sirven tambien como posicion en los arreglos de abajo
final int NIVEL_BAJO = 0;
final int NIVEL_NORMAL = 1;
final int NIVEL_CRITICO = 2;
final String[] TEXTO_NIVEL = { "BAJO", "NORMAL", "CRITICO" };

// Paleta de colores del tema oscuro
final color COLOR_FONDO = color(9, 15, 28);
final color COLOR_FONDO_CLARO = color(17, 28, 48);
final color COLOR_PANEL = color(20, 32, 54);
final color COLOR_BORDE = color(62, 84, 118);
final color COLOR_TEXTO = color(232, 241, 255);
final color COLOR_TEXTO_SUAVE = color(145, 165, 197);
final color COLOR_NORMAL = color(45, 212, 167);
final color COLOR_BAJO = color(245, 185, 66);
final color COLOR_CRITICO = color(255, 92, 108);
final color COLOR_ACENTO = color(76, 141, 255);

// Un color por nivel, en el mismo orden que los niveles (BAJO, NORMAL, CRITICO)
// Tiene que ir despues de los colores de arriba porque los usa al crearse
final color[] COLOR_NIVEL = { COLOR_BAJO, COLOR_NORMAL, COLOR_CRITICO };