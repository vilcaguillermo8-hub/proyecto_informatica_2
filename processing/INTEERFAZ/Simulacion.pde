/**
 * Simulacion.pde
 * Aca esta TODO lo que inventa valores cuando no hay un Arduino enviando datos
 * Es el unico archivo que usa random() para generar mediciones
 * El resto del programa solo llama a simulacionLeer() (ver Logica.pde)
 * y no sabe como se generan los numeros
 */

// Probabilidad de que una lectura de un salto grande en vez de caminar un paso
final float PROBABILIDAD_EVENTO_ALEATORIO = 0.045;

// Un dato por variable, en el mismo orden que EstadoSistema.variables
// El orden es: humedad, viento, potencia, temperatura
final float[] PASO_SIMULACION = { 1.2, 0.9, 8.0, 0.8 };
final float[] VALOR_INICIAL = { 48.0, 8.0, 80.0, 24.0 };

/**
 * Pone cada variable en su valor de arranque
 * Se llama una sola vez desde setup()
 */
void simulacionIniciar(EstadoSistema estado) {
  for (int i = 0; i < estado.variables.length; i++) {
    estado.variables[i].establecerValor(VALOR_INICIAL[i]);
  }
}

/**
 * Genera una lectura nueva para las cuatro variables
 * Se llama desde logicaActualizar() solo cuando no llegan datos del Arduino
 */
void simulacionLeer(EstadoSistema estado) {
  for (int i = 0; i < estado.variables.length; i++) {
    simularVariable(estado.variables[i], PASO_SIMULACION[i]);
  }
}

/**
 * Cada lectura camina un paso al azar desde el valor anterior
 * De vez en cuando da un salto a cualquier punto del rango (evento aleatorio)
 * establecerValor() se encarga de no salirse del rango de la variable
 */
void simularVariable(VariableMonitorizada variable, float paso) {
  float candidato = variable.valor + random(-paso, paso);

  if (random(1.0) < PROBABILIDAD_EVENTO_ALEATORIO) {
    candidato = random(variable.minimo, variable.maximo);
  }

  variable.establecerValor(candidato);
}
