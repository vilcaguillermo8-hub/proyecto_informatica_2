/**
 * Interfaz.pde
 * Todo lo que se ve en pantalla
 * Las funciones de aca solo leen el estado y dibujan
 * (los botones estan en Botones.pde y el grafico de Euler en GraficoEuler.pde)
 */

// Las fuentes se cargan una sola vez al arrancar
// Si el sistema no tiene alguna, createFont usa una parecida
PFont fuenteTitulo = null;
PFont fuenteCuerpo = null;
PFont fuenteDatos = null;

void inicializarFuentes() {
  fuenteTitulo = createFont("Segoe UI Semibold", 26, true);
  fuenteCuerpo = createFont("Segoe UI", 14, true);
  fuenteDatos = createFont("Consolas", 26, true);
}

/**
 * Dibujo de la pantalla completa
 */
void interfazDibujarPantalla(EstadoSistema estado,
                             ListaEnlazadaEventos bitacora,
                             GraficoEstadoEuler grafico) {
  dibujarFondo();
  dibujarCabecera(estado);
  dibujarAreaVariables(estado);
  dibujarPanelLateral(bitacora, grafico);
  dibujarPie();
}

/**
 * Pinto todo el fondo con un degradado y una grilla suave
 */
void dibujarFondo() {
  pushStyle();
  noStroke();
  for (int y = 0; y < height; y += 6) {
    float factor = y / (float) max(height, 1);
    fill(lerpColor(COLOR_FONDO, COLOR_FONDO_CLARO, factor));
    rect(0, y, width, 6);
  }

  stroke(COLOR_BORDE, 16);
  strokeWeight(1);
  for (int x = 0; x < width; x += 40) {
    line(x, 0, x, height);
  }
  for (int y = 0; y < height; y += 40) {
    line(0, y, width, y);
  }
  popStyle();
}

/**
 * Muestro el titulo y el nombre del sistema en la franja superior
 * Tambien dice de donde vienen los datos en este momento
 */
void dibujarCabecera(EstadoSistema estado) {
  String origen = serieHayDatosRecientes() ? "datos en vivo del Arduino" : "telemetria simulada";

  pushStyle();
  noStroke();
  fill(COLOR_ACENTO);
  rect(0, 0, width, 4);

  textFont(fuenteTitulo);
  textSize(26);
  textAlign(LEFT, TOP);
  fill(COLOR_TEXTO);
  text("MONITOREO · GENERADOR EOLICO", 28, 20);

  textFont(fuenteCuerpo);
  textSize(13);
  fill(COLOR_TEXTO_SUAVE);
  text("Sistema " + estado.identificador + "  ·  " + origen, 28, 58);
  popStyle();
}

/**
 * Acomodo las cuatro tarjetas en una grilla de dos columnas y dos filas
 */
void dibujarAreaVariables(EstadoSistema estado) {
  float margen = 28.0;
  float anchoIzquierdo = width * 0.62;
  float separacion = 16.0;
  float yInicial = 104.0;
  float anchoTarjeta = (anchoIzquierdo - separacion) / 2.0;
  float altoDisponible = height - yInicial - ALTO_PIE - 16.0;
  float altoTarjeta = (altoDisponible - separacion) / 2.0;

  for (int i = 0; i < estado.variables.length; i++) {
    int fila = i / 2;
    int columna = i % 2;
    float x = margen + columna * (anchoTarjeta + separacion);
    float y = yInicial + fila * (altoTarjeta + separacion);
    dibujarTarjetaVariable(estado.variables[i], x, y, anchoTarjeta, altoTarjeta);
  }
}

/**
 * Cada tarjeta muestra nombre, descripcion, valor, medidor circular y barra de rangos
 * El color del borde cambia segun el nivel de la variable
 */
void dibujarTarjetaVariable(VariableMonitorizada variable,
                            float x, float y, float ancho, float alto) {
  int nivel = variable.obtenerNivel();
  color tono = COLOR_NIVEL[nivel];

  pushStyle();
  noStroke();
  fill(0, 90);
  rect(x + 5, y + 7, ancho, alto, 16);

  fill(COLOR_PANEL);
  stroke(tono, 120);
  strokeWeight(1.4);
  rect(x, y, ancho, alto, 16);

  noStroke();
  fill(tono);
  rect(x, y + 16, 5, alto - 32, 3);

  textFont(fuenteCuerpo);
  textSize(14);
  textAlign(LEFT, TOP);
  fill(COLOR_TEXTO);
  text(variable.nombre, x + 22, y + 20);

  textSize(11);
  fill(COLOR_TEXTO_SUAVE);
  text(variable.descripcion, x + 22, y + 42);

  dibujarInsigniaNivel(nivel, x + ancho - 118.0, y + 18.0);

  float centroX = x + 74.0;
  float centroY = y + 130.0;
  dibujarMedidor(centroX, centroY, 94.0, variable.obtenerFraccion(), tono);

  // Valor grande, con una flecha si esta fuera del rango normal
  textFont(fuenteDatos);
  textSize(29);
  textAlign(LEFT, CENTER);
  fill(COLOR_TEXTO);
  text(variable.formatearValor() + simboloDireccion(variable.obtenerDireccion()),
       x + 138, centroY - 10);

  textFont(fuenteCuerpo);
  textSize(13);
  textAlign(LEFT, TOP);
  fill(COLOR_TEXTO_SUAVE);
  text(variable.unidad, x + 140, centroY + 12);

  textSize(11);
  text("Rango normal: " + variable.formatearRango(), x + 22, y + alto - 76);

  dibujarBarraRango(x + 22, y + alto - 44, ancho - 44, variable, tono);
  popStyle();
}

/**
 * La etiqueta con NORMAL, BAJO o CRITICO y el color que le corresponde
 */
void dibujarInsigniaNivel(int nivel, float x, float y) {
  color tono = COLOR_NIVEL[nivel];
  pushStyle();
  noStroke();
  fill(tono, 48);
  rect(x, y, 100, 26, 13);
  fill(tono);
  textFont(fuenteCuerpo);
  textSize(11);
  textAlign(CENTER, CENTER);
  text(TEXTO_NIVEL[nivel], x + 50, y + 13);
  popStyle();
}

/**
 * El arco gris marca el rango completo
 * El arco de color muestra la parte que ya se lleno con el valor actual
 */
void dibujarMedidor(float cx, float cy, float diametro, float fraccion, color tono) {
  float inicio = PI * 0.75;
  float barrido = PI * 1.5;

  pushStyle();
  noFill();
  stroke(COLOR_BORDE, 170);
  strokeWeight(9);
  arc(cx, cy, diametro, diametro, inicio, inicio + barrido);

  stroke(tono);
  arc(cx, cy, diametro, diametro, inicio, inicio + barrido * fraccion);

  noStroke();
  fill(COLOR_TEXTO_SUAVE);
  textFont(fuenteCuerpo);
  textSize(11);
  textAlign(CENTER, CENTER);
  text(round(fraccion * 100.0) + "%", cx, cy);
  popStyle();
}

/**
 * Pinto la zona normal en verde y los extremos en rojo
 * Despues pongo una marca fina en el lugar donde cae el valor actual
 */
void dibujarBarraRango(float x, float y, float ancho,
                       VariableMonitorizada variable, color tono) {
  float inicioNormal = variable.fraccionDe(variable.limiteBajo);
  float finNormal = variable.fraccionDe(variable.limiteNormalAlto);
  float critIzq = variable.fraccionDe(variable.limiteCriticoBajo);
  float critDer = variable.fraccionDe(variable.limiteCriticoAlto);
  float posicion = variable.obtenerFraccion();

  pushStyle();
  noStroke();
  fill(COLOR_BORDE, 90);
  rect(x, y, ancho, 8, 4);

  fill(COLOR_NORMAL, 75);
  rect(x + ancho * inicioNormal, y, ancho * (finNormal - inicioNormal), 8, 4);

  fill(COLOR_CRITICO, 65);
  rect(x, y, ancho * critIzq, 8, 4);
  rect(x + ancho * critDer, y, ancho * (1.0 - critDer), 8, 4);

  fill(tono);
  rect(x + ancho * posicion - 2, y - 5, 4, 18, 2);
  popStyle();
}

/**
 * Reparto la columna derecha solo entre bitacora y grafico de Euler
 */
void dibujarPanelLateral(ListaEnlazadaEventos bitacora, GraficoEstadoEuler grafico) {
  float margen = 28.0;
  float x = margen + width * 0.62 + 16.0;
  float ancho = width - x - margen;
  float y = 104.0;
  float separacion = 16.0;

  float altoBitacora = 220.0;
  dibujarPanelBitacora(x, y, ancho, altoBitacora, bitacora);

  float yGrafico = y + altoBitacora + separacion;
  float altoGrafico = height - yGrafico - ALTO_PIE - 16.0;
  dibujarPanelEstadoEuler(x, yGrafico, ancho, altoGrafico, grafico);
}

/**
 * Muestro los ultimos eventos, del mas reciente al mas viejo
 * Por eso pido a la lista desde el final hacia atras
 */
void dibujarPanelBitacora(float x, float y, float ancho, float alto,
                          ListaEnlazadaEventos bitacora) {
  pushStyle();
  fill(COLOR_PANEL);
  stroke(COLOR_BORDE, 120);
  strokeWeight(1);
  rect(x, y, ancho, alto, 16);

  noStroke();
  textFont(fuenteCuerpo);
  textSize(12);
  fill(COLOR_TEXTO_SUAVE);
  textAlign(LEFT, TOP);
  text("BITACORA DE EVENTOS", x + 18, y + 16);

  int visibles = min(MAX_EVENTOS_VISIBLES, bitacora.cantidad);
  float altoFila = (alto - 52.0) / (float) MAX_EVENTOS_VISIBLES;

  for (int i = 0; i < visibles; i++) {
    RegistroEvento evento = bitacora.obtener(bitacora.cantidad - 1 - i);
    float filaY = y + 48 + i * altoFila;

    fill(COLOR_NIVEL[evento.nivel]);
    ellipse(x + 24, filaY + 9, 7, 7);

    fill(COLOR_TEXTO);
    textSize(10.5);
    text(evento.formatearLinea(), x + 36, filaY, ancho - 54, altoFila);
  }
  popStyle();
}

/**
 * La franja de abajo: estado del enlace con el Arduino y los botones
 */
void dibujarPie() {
  float y = height - ALTO_PIE;

  // Los botones van debajo de las dos lineas de texto
  botonesPosicionar(y + 46.0);

  pushStyle();
  noStroke();
  fill(COLOR_FONDO_CLARO, 235);
  rect(0, y, width, ALTO_PIE);
  stroke(COLOR_BORDE, 100);
  strokeWeight(1);
  line(0, y, width, y);

  noStroke();
  textFont(fuenteCuerpo);
  textSize(11);
  textAlign(LEFT, TOP);

  // Primera fila: lo que informa el Arduino
  fill(COLOR_TEXTO);
  text("Enlace: " + controlPlanta.nombreEstado()
       + "   V " + nf(tensionSerieV, 1, 1) + " V"
       + "   I " + round(corrienteSerieMa) + " mA"
       + "   E " + nf(energiaSerieMwh, 1, 2) + " mWh"
       + "   Umbral " + nf(umbralSerieV, 1, 1) + " V"
       + "   Estado " + NOMBRE_ESTADO_ARDUINO[estadoSerie], 28, y + 8);

  // Segunda fila: mensaje que se esta escribiendo o resultado de la ultima orden
  if (controlPlanta.escribiendo) {
    fill(COLOR_BAJO);
    text("Mensaje para la OLED (Enter o ENVIAR envia, Esc cancela): " + controlPlanta.borrador + "_", 28, y + 26);
  } else {
    fill(COLOR_TEXTO_SUAVE);
    text(controlPlanta.ultimoResultado, 28, y + 26);
  }

  botonesDibujar();
  popStyle();
}

/**
 * Devuelvo una flecha segun el valor este debajo o encima del rango normal
 * Si esta bien, devuelvo un texto vacio para que no se vea nada
 */
String simboloDireccion(int direccion) {
  if (direccion < 0) {
    return " ↓";
  }
  if (direccion > 0) {
    return " ↑";
  }
  return "";
}