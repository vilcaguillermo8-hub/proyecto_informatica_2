import processing.serial.*;

/**
 * GeneradorEolicoMetodosNumericos.pde
 * Archivo principal del sketch
 * Aca estan las variables globales y las funciones que Processing llama solo
 * Este proyecto es igual a GeneradorEolicoUI pero suma un grafico con Euler
 */

// Guardo el estado de los cuatro sensores en una sola variable
// Asi todas las funciones miran los mismos datos
EstadoSistema estadoSistema = null;

// Historial de eventos, guardado como lista enlazada
ListaEnlazadaEventos bitacoraEventos = null;

// Historial del estado general calculado con Euler
GraficoEstadoEuler graficoEstado = null;

// Maquina de estados del enlace con la planta y envio de ordenes al Arduino
ControlPlanta controlPlanta = null;

// Areas de los botones del pie
// se crean vacias y les doy su posicion real cuando dibujo el pie
Rect botonGuardar = null;
Rect botonLimpiar = null;
Rect botonParo = null;
Rect botonRearme = null;

void setup() {
  size(1280, 800);
  surface.setResizable(true);
  smooth();
  frameRate(CUADROS_POR_SEGUNDO);

  // Preparamos fuentes y botones antes de usarlos
  inicializarFuentes();
  inicializarBotones();

  // Creo el estado y la bitacora con new
  // Son objetos distintos, pero se pasan por referencia a las demas funciones
  estadoSistema = new EstadoSistema(IDENTIFICADOR_SISTEMA);
  bitacoraEventos = new ListaEnlazadaEventos(CAPACIDAD_MAXIMA_BITACORA);

  // Creo el grafico vacio, se va llenando con cada lectura nueva
  graficoEstado = new GraficoEstadoEuler();

  // El control tiene que existir antes de abrir el puerto, porque serialEvent lo usa
  controlPlanta = new ControlPlanta();

  // Abro el puerto serie si hay una placa conectada
  // Si no hay, la simulacion sigue funcionando igual que antes
  inicializarSerie();

  // Con esto se leen umbrales del archivo y deja constancia de que arranque
  persistenciaCargarConfiguracion(estadoSistema);
  registrarEvento(NIVEL_NORMAL, "Interfaz iniciada");

}

// En cada cuadro se actualizan los datos y despues dibuja
void draw() {
  controlPlanta.actualizar();
  logicaActualizarSimulacion(estadoSistema, bitacoraEventos, graficoEstado);
  interfazDibujarPantalla(estadoSistema, bitacoraEventos, graficoEstado);
}

// El teclado sirve para las mismas acciones que los botones
void keyPressed() {
  // Primero el control de la planta: si usa la tecla (P, R, X, +, -, 1-3, M), no sigo
  if (controlPlanta.procesarTecla(key, keyCode)) {
    // Esc cierra el sketch; lo anulo para que solo cancele el mensaje
    if (key == ESC) {
      key = 0;
    }
    return;
  }

  char tecla = Character.toLowerCase(key);

  if (tecla == 'g') {
    persistenciaGuardarBitacora(bitacoraEventos);
  } else if (tecla == 'c') {
    bitacoraEventos.limpiar();
    registrarEvento(NIVEL_NORMAL, "Bitacora limpiada por el operador");
  }
}

// El mouse sirve pa los botones
void mousePressed() {
  // Primero averigua si el clic fue dentro de algun boton
  int boton = interfazObtenerBotonEn(mouseX, mouseY);

  if (boton == BOTON_GUARDAR) {
    persistenciaGuardarBitacora(bitacoraEventos);
  } else if (boton == BOTON_LIMPIAR) {
    bitacoraEventos.limpiar();
    registrarEvento(NIVEL_NORMAL, "Bitacora limpiada por el operador");
  } else if (boton == BOTON_PARO) {
    controlPlanta.pedirParo();
  } else if (boton == BOTON_REARME) {
    controlPlanta.pedirRearme();
  }
}
