/**
 * GraficoEuler.pde
 * Aca aplico el metodo de Euler al estado general del aerogenerador y lo dibujo
 * El estado se vuelve un numero continuo para poder graficar su evolucion
 * El objetivo sale del nivel general de las cuatro variables (ver Logica.pde)
 */

/**
 * GraficoEstadoEuler
 * Guarda un valor continuo que representa el estado general
 * Ese valor va de 0 a 2 y se actualiza con Euler en cada lectura nueva
 * BAJO vale 0, NORMAL vale 1 y CRITICO vale 2
 * Asi el grafico queda con BAJO abajo, NORMAL en el medio y CRITICO arriba
 */
class GraficoEstadoEuler {
  // Valor ya integrado, empieza en el medio porque el arranque es NORMAL
  float estadoSuavizado = 1.0;

  // Paso de tiempo entre lecturas, sale de la configuracion del sketch
  float paso = 0.4;

  // Ganancia de la ecuacion, define que tan rapido se acerca al objetivo
  float ganancia = 1.6;

  // Historial en orden cronologico, la primera muestra es la mas vieja
  float[] valores = new float[CANTIDAD_MUESTRAS_ESTADO];
  int cantidad = 0;

  GraficoEstadoEuler() {
    paso = CUADROS_POR_LECTURA / (float) CUADROS_POR_SEGUNDO;
    registrarMuestra(estadoSuavizado);
  }

  /**
   * Un paso de Euler sobre la ecuacion ds/dt = k(objetivo - s)
   * La formula que aplico es s(t+dt) = s(t) + k(objetivo - s(t))dt
   * Como BAJO vale 0, NORMAL 1 y CRITICO 2, el numero del nivel general
   * ya es el objetivo al que quiere llegar el estado
   * Asi el estado no salta de golpe y la transicion se ve en el grafico
   */
  void actualizar(int nivelGeneral) {
    float derivada = ganancia * (nivelGeneral - estadoSuavizado);
    estadoSuavizado = constrain(estadoSuavizado + derivada * paso, 0.0, 2.0);
    registrarMuestra(estadoSuavizado);
  }

  /**
   * Guarda la muestra nueva al final del historial
   * Cuando se llena, corro todo una posicion y descarto la mas vieja
   */
  void registrarMuestra(float valor) {
    if (cantidad < valores.length) {
      valores[cantidad] = valor;
      cantidad++;
      return;
    }

    for (int i = 0; i < valores.length - 1; i++) {
      valores[i] = valores[i + 1];
    }
    valores[valores.length - 1] = valor;
  }

  /**
   * Traduce un valor suavizado a su nivel
   * Los cortes estan en un tercio y dos tercios para coincidir con las franjas
   */
  int nivelDe(float valor) {
    if (valor >= 4.0 / 3.0) {
      return NIVEL_CRITICO;
    }
    if (valor >= 2.0 / 3.0) {
      return NIVEL_NORMAL;
    }
    return NIVEL_BAJO;
  }
}

/**
 * Dibujo el panel del grafico con su titulo y tres franjas horizontales
 * Arriba queda CRITICO, en el medio NORMAL y abajo BAJO
 * La linea se pinta con el color del nivel de cada muestra
 */
void dibujarPanelEstadoEuler(float x, float y, float ancho, float alto,
                             GraficoEstadoEuler grafico) {
  if (alto < 60.0) {
    return;
  }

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
  text("ESTADO GENERAL POR EULER", x + 18.0, y + 14.0);

  // Area interior donde va el grafico
  float gx = x + 10.0;
  float gy = y + 40.0;
  float gancho = ancho - 20.0;
  float galto = alto - 50.0;
  float tercio = galto / 3.0;

  fill(COLOR_FONDO, 170);
  rect(gx, gy, gancho, galto, 10);

  // Franjas de color, de arriba hacia abajo: CRITICO, NORMAL y BAJO
  fill(COLOR_CRITICO, 26);
  rect(gx + 1.0, gy + 1.0, gancho - 2.0, tercio - 1.0);
  fill(COLOR_NORMAL, 26);
  rect(gx + 1.0, gy + tercio, gancho - 2.0, tercio);
  fill(COLOR_BAJO, 26);
  rect(gx + 1.0, gy + 2.0 * tercio, gancho - 2.0, tercio - 1.0);

  // Lineas de guia
  stroke(COLOR_BORDE, 80);
  line(gx, gy + tercio, gx + gancho, gy + tercio);
  line(gx, gy + 2.0 * tercio, gx + gancho, gy + 2.0 * tercio);
  for (int i = 1; i < 4; i++) {
    line(gx + gancho * i / 4.0, gy, gx + gancho * i / 4.0, gy + galto);
  }

  // Etiquetas de cada franja
  textSize(9);
  textAlign(LEFT, CENTER);
  noStroke();
  fill(COLOR_CRITICO, 220);
  text("CRITICO", gx + 8.0, gy + tercio * 0.5);
  fill(COLOR_NORMAL, 230);
  text("NORMAL", gx + 8.0, gy + tercio * 1.5);
  fill(COLOR_BAJO, 220);
  text("BAJO", gx + 8.0, gy + tercio * 2.5);

  // Linea del historial, cada tramo con el color del nivel de su muestra
  float pasoX = gancho / (float) (grafico.valores.length - 1);
  strokeWeight(2);
  for (int i = 1; i < grafico.cantidad; i++) {
    stroke(COLOR_NIVEL[grafico.nivelDe(grafico.valores[i])], 225);
    line(gx + (i - 1) * pasoX, mapearYEstado(grafico.valores[i - 1], gy, galto),
         gx + i * pasoX, mapearYEstado(grafico.valores[i], gy, galto));
  }

  // Punto en la ultima muestra
  int ultimo = grafico.cantidad - 1;
  noStroke();
  fill(COLOR_NIVEL[grafico.nivelDe(grafico.valores[ultimo])]);
  ellipse(gx + ultimo * pasoX, mapearYEstado(grafico.valores[ultimo], gy, galto), 8, 8);
  popStyle();
}

/**
 * Pasa un valor de 0 a 2 a una altura del grafico
 * El 0 queda abajo y el 2 arriba del todo
 */
float mapearYEstado(float valor, float y, float alto) {
  return y + alto - constrain(valor, 0.0, 2.0) * 0.5 * alto;
}