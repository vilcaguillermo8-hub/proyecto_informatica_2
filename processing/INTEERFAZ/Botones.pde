/**
 * Botones.pde
 * Todos los comandos del operador son botones en el pie de la ventana
 * Antes algunos solo se podian dar con el teclado (G, C, P, R, X, +, -, 1-3, M)
 * Ahora cada uno tiene su boton; el teclado queda solo para escribir el mensaje de la OLED
 */

// Cada accion tiene un numero que es tambien su posicion en el arreglo de botones
final int ACC_PARO = 0;
final int ACC_REARME = 1;
final int ACC_RESET = 2;
final int ACC_UMBRAL_MENOS = 3;
final int ACC_UMBRAL_MAS = 4;
final int ACC_MENSAJE = 5;
final int ACC_PAGINA_1 = 6;
final int ACC_PAGINA_2 = 7;
final int ACC_PAGINA_3 = 8;
final int ACC_GUARDAR = 9;
final int ACC_LIMPIAR = 10;
final int CANTIDAD_BOTONES = 11;

/**
 * Boton
 * Guarda la etiqueta, el color y el rectangulo donde esta
 * La posicion se calcula en botonesPosicionar() porque depende del ancho de la ventana
 */
class Boton {
  String etiqueta = "";
  color tono = 0;
  float x = 0.0;
  float y = 0.0;
  float ancho = 1.0;
  float alto = 1.0;

  Boton(String texto, color colorBoton) {
    etiqueta = texto;
    tono = colorBoton;
  }

  boolean contiene(float px, float py) {
    return px >= x && px <= x + ancho && py >= y && py <= y + alto;
  }

  // Si el mouse esta encima subo la transparencia para dar sensacion de resaltado
  void dibujar() {
    int alfa = contiene(mouseX, mouseY) ? 85 : 42;

    pushStyle();
    noStroke();
    fill(tono, alfa);
    rect(x, y, ancho, alto, 8);
    stroke(tono, 165);
    strokeWeight(1);
    noFill();
    rect(x, y, ancho, alto, 8);

    noStroke();
    fill(COLOR_TEXTO);
    textFont(fuenteCuerpo);
    textSize(11);
    textAlign(CENTER, CENTER);
    text(etiqueta, x + ancho / 2.0, y + alto / 2.0);
    popStyle();
  }
}

Boton[] botones = new Boton[CANTIDAD_BOTONES];

// Creo los botones con su etiqueta y su color
void botonesCrear() {
  botones[ACC_PARO] = new Boton("PARO", COLOR_CRITICO);
  botones[ACC_REARME] = new Boton("REARME", COLOR_ACENTO);
  botones[ACC_RESET] = new Boton("RESET PLANTA", COLOR_BAJO);
  botones[ACC_UMBRAL_MENOS] = new Boton("UMBRAL -", COLOR_ACENTO);
  botones[ACC_UMBRAL_MAS] = new Boton("UMBRAL +", COLOR_ACENTO);
  botones[ACC_MENSAJE] = new Boton("MENSAJE OLED", COLOR_ACENTO);
  botones[ACC_PAGINA_1] = new Boton("OLED PAG 1", COLOR_TEXTO_SUAVE);
  botones[ACC_PAGINA_2] = new Boton("OLED PAG 2", COLOR_TEXTO_SUAVE);
  botones[ACC_PAGINA_3] = new Boton("OLED PAG 3", COLOR_TEXTO_SUAVE);
  botones[ACC_GUARDAR] = new Boton("GUARDAR LOG", COLOR_NORMAL);
  botones[ACC_LIMPIAR] = new Boton("LIMPIAR LOG", COLOR_BAJO);
}

/**
 * Acomodo los botones en una grilla de 6 por fila
 * Uso width, asi se ajustan solos si cambia el tamaño de la ventana
 */
void botonesPosicionar(float yInicial) {
  int porFila = 6;
  float margen = 28.0;
  float separacion = 10.0;
  float ancho = (width - 2.0 * margen - (porFila - 1) * separacion) / porFila;

  for (int i = 0; i < botones.length; i++) {
    botones[i].x = margen + (i % porFila) * (ancho + separacion);
    botones[i].y = yInicial + (i / porFila) * 36.0;
    botones[i].ancho = ancho;
    botones[i].alto = 28.0;
  }
}

void botonesDibujar() {
  // El boton de mensaje cambia de texto mientras se escribe
  botones[ACC_MENSAJE].etiqueta = controlPlanta.etiquetaMensaje();

  for (int i = 0; i < botones.length; i++) {
    botones[i].dibujar();
  }
}

// Busco si el clic cayo en algun boton y, si es asi, ejecuto su accion
void botonesClic(float px, float py) {
  for (int i = 0; i < botones.length; i++) {
    if (botones[i].contiene(px, py)) {
      ejecutarAccion(i);
      return;
    }
  }
}

/**
 * Cada boton llama a la misma funcion que antes llamaba la tecla correspondiente
 */
void ejecutarAccion(int accion) {
  if (accion == ACC_PARO) {
    controlPlanta.pedirParo();
  } else if (accion == ACC_REARME) {
    controlPlanta.pedirRearme();
  } else if (accion == ACC_RESET) {
    controlPlanta.enviarOrden("RESET", "CMD:RESET");
  } else if (accion == ACC_UMBRAL_MENOS) {
    controlPlanta.cambiarUmbral(-UMBRAL_PASO_V);
  } else if (accion == ACC_UMBRAL_MAS) {
    controlPlanta.cambiarUmbral(UMBRAL_PASO_V);
  } else if (accion == ACC_MENSAJE) {
    controlPlanta.alternarMensaje();
  } else if (accion >= ACC_PAGINA_1 && accion <= ACC_PAGINA_3) {
    // Los botones de pagina estan seguidos: el primero es la pagina 0 de la OLED
    controlPlanta.enviarOrden("PAGINA", "CMD:PAGINA=" + (accion - ACC_PAGINA_1));
  } else if (accion == ACC_GUARDAR) {
    persistenciaGuardarBitacora(bitacoraEventos);
  } else if (accion == ACC_LIMPIAR) {
    bitacoraEventos.limpiar();
    registrarEvento(NIVEL_NORMAL, "Bitacora limpiada por el operador");
  }
}
