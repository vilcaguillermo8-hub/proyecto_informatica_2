/**
 * GeneradorEolico.pde
 * Archivo principal del sketch
 * Aca estan las variables globales y las funciones que Processing llama solo
 *
 * Archivos del sketch
 *   Configuracion.pde   constantes y colores
 *   Simulacion.pde      valores inventados cuando no hay Arduino (separado del resto)
 *   Serie.pde           datos reales que llegan del Arduino
 *   Modelo.pde          clases con los datos de las variables
 *   Logica.pde          actualiza las variables y detecta cambios de nivel
 *   ListaEnlazada.pde   bitacora con nodos enlazados
 *   Persistencia.pde    lectura y escritura de archivos
 *   ControlPlanta.pde   maquina de estados del enlace y ordenes al Arduino
 *   Botones.pde         botones del pie y las acciones que ejecutan
 *   GraficoEuler.pde    metodo de Euler y su grafico
 *   Interfaz.pde        todo lo demas que se dibuja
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

void setup() {
  size(1280, 800);
  surface.setResizable(true);
  frameRate(CUADROS_POR_SEGUNDO);

  // Preparamos fuentes y botones antes de usarlos
  inicializarFuentes();
  botonesCrear();

  // Creo el estado y la bitacora con new
  // Son objetos distintos, pero se pasan por referencia a las demas funciones
  estadoSistema = new EstadoSistema(IDENTIFICADOR_SISTEMA);
  simulacionIniciar(estadoSistema);
  bitacoraEventos = new ListaEnlazadaEventos(CAPACIDAD_MAXIMA_BITACORA);

  // Creo el grafico, se va llenando con cada lectura nueva
  graficoEstado = new GraficoEstadoEuler();

  // El control tiene que existir antes de abrir el puerto, porque serialEvent lo usa
  controlPlanta = new ControlPlanta();

  // Abro el puerto serie si hay una placa conectada
  // Si no hay, la simulacion funciona igual
  inicializarSerie();

  // Con esto se leen umbrales del archivo y deja constancia de que arranque
  persistenciaCargarConfiguracion(estadoSistema);
  registrarEvento(NIVEL_NORMAL, "Interfaz iniciada");
}

// En cada cuadro se actualizan los datos y despues dibuja
void draw() {
  controlPlanta.actualizar();
  logicaActualizar(estadoSistema, graficoEstado);
  interfazDibujarPantalla(estadoSistema, bitacoraEventos, graficoEstado);
}

// El teclado solo se usa para escribir el mensaje de la OLED
// Todos los comandos son botones
void keyPressed() {
  if (controlPlanta.escribiendo) {
    controlPlanta.escribirTecla(key);

    // Esc cierra el sketch; lo anulo para que solo cancele el mensaje
    if (key == ESC) {
      key = 0;
    }
  }
}

// El mouse maneja los botones
void mousePressed() {
  botonesClic(mouseX, mouseY);
}