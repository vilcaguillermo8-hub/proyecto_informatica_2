/**
 * Persistencia.pde
 * Aca se leen y escriben archivos de texto
 * Los archivos van dentro de la carpeta data de Processing
 */

/**
 * Lee configuracion.txt y aplica los umbrales al estado
 * Cada linea tiene la forma prefijo.umbral=valor
 * Las lineas vacias y las que empiezan con # se ignoran
 * Si el archivo no existe se quedan los umbrales que ya traia el programa
 * Devuelve true si pudo aplicar al menos un parametro
 */
boolean persistenciaCargarConfiguracion(EstadoSistema estado) {
  // loadStrings devuelve null cuando el archivo no existe
  String[] lineas = loadStrings(dataPath(RUTA_CONFIGURACION));

  if (lineas == null) {
    registrarEvento(NIVEL_BAJO, "No se encontro configuracion; se usan los umbrales por defecto");
    return false;
  }

  int parametrosAplicados = 0;

  for (int i = 0; i < lineas.length; i++) {
    String linea = trim(lineas[i]);

    if (linea.length() == 0 || linea.startsWith("#")) {
      continue;
    }

    // El signo = separa la clave del valor, y el punto separa el prefijo del umbral
    String[] partes = split(linea, '=');
    if (partes.length != 2) {
      println("ERROR: linea " + (i + 1) + " invalida: " + linea);
      continue;
    }

    String[] clave = split(trim(partes[0]), '.');
    float numero = parseFloat(trim(partes[1]));

    // NaN es el unico valor que no es igual a si mismo
    if (clave.length != 2 || numero != numero) {
      println("ERROR: linea " + (i + 1) + " invalida: " + linea);
      continue;
    }

    VariableMonitorizada variable = estado.obtenerVariablePorPrefijo(clave[0]);
    if (variable != null && variable.establecerUmbral(clave[1], numero)) {
      parametrosAplicados++;
    } else {
      println("ERROR: clave desconocida o umbral invalido: " + linea);
    }
  }

  registrarEvento(NIVEL_NORMAL, "Configuracion cargada: " + parametrosAplicados + " parametros");
  return parametrosAplicados > 0;
}

// Dice si ya escribi el encabezado de esta sesion en bitacora.txt
boolean sesionMarcada = false;

/**
 * Agrega a bitacora.txt los eventos que todavia no se guardaron
 * saveStrings pisa el archivo, asi que primero leo lo que ya habia
 * y le sumo las lineas nuevas al final
 * Cada evento se marca como guardado, asi no se repite si guardo dos veces
 * Al primer guardado de cada ejecucion se escribe una linea con la fecha
 */
void persistenciaGuardarBitacora(ListaEnlazadaEventos bitacora) {
  // Recorro los nodos y junto las lineas de los eventos sin guardar
  String[] nuevas = new String[0];
  for (NodoEvento nodo = bitacora.cabeza; nodo != null; nodo = nodo.siguiente) {
    if (!nodo.dato.guardado) {
      nuevas = append(nuevas, nodo.dato.formatearLinea());
    }
  }

  if (nuevas.length == 0) {
    registrarEvento(NIVEL_BAJO, "No hay eventos nuevos para guardar");
    return;
  }

  if (!sesionMarcada) {
    String encabezado = "=== Sesion " + nf(day(), 2) + "/" + nf(month(), 2) + "/" + year()
                      + " " + nf(hour(), 2) + ":" + nf(minute(), 2) + ":" + nf(second(), 2) + " ===";
    nuevas = splice(nuevas, encabezado, 0);
    sesionMarcada = true;
  }

  // Si el archivo todavia no existe, loadStrings devuelve null y arranco de cero
  String[] anteriores = loadStrings(dataPath(RUTA_BITACORA));
  if (anteriores == null) {
    anteriores = new String[0];
  }

  try {
    saveStrings(dataPath(RUTA_BITACORA), concat(anteriores, nuevas));
  } catch (Exception error) {
    println("ERROR al guardar bitacora: " + error.getMessage());
    return;
  }

  // Si el guardado salio bien, marco los eventos para no repetirlos
  for (NodoEvento nodo = bitacora.cabeza; nodo != null; nodo = nodo.siguiente) {
    nodo.dato.guardado = true;
  }
  registrarEvento(NIVEL_NORMAL, "Bitacora guardada en " + RUTA_BITACORA);
}