/**
 * ListaEnlazada.pde
 * Aca armo la bitacora con una lista enlazada
 * Cada evento queda en un nodo y cada nodo apunta al siguiente
 */

/**
 * NodoEvento
 * Es una celda de la lista
 * Existe porque el historial necesita guardar un evento y ademas saber cual viene despues
 * El campo siguiente es una referencia al proximo nodo, no una copia del nodo
 */
class NodoEvento {
  RegistroEvento dato = null;
  NodoEvento siguiente = null;

  NodoEvento(RegistroEvento evento) {
    dato = evento;
  }
}

/**
 * ListaEnlazadaEventos
 * Administra la secuencia de eventos
 * Cuando paso la capacidad, saco el nodo mas viejo para no acumular memoria
 * La cabeza siempre apunta al primer evento guardado
 */
class ListaEnlazadaEventos {
  NodoEvento cabeza = null;
  int cantidad = 0;
  int capacidadMaxima = 0;

  ListaEnlazadaEventos(int capacidad) {
    capacidadMaxima = capacidad;
  }

  void agregar(RegistroEvento evento) {
    // Creo el nodo nuevo con new, por eso cada evento ocupa su propia memoria
    NodoEvento nodoNuevo = new NodoEvento(evento);

    // Si la lista esta vacia, el nuevo nodo pasa a ser la cabeza
    // Si no, recorro hasta el final y engancho el nodo ahi
    if (cabeza == null) {
      cabeza = nodoNuevo;
    } else {
      NodoEvento actual = cabeza;
      while (actual.siguiente != null) {
        actual = actual.siguiente;
      }
      actual.siguiente = nodoNuevo;
    }

    cantidad++;

    // Como siempre agrego al final, el primero es el mas antiguo
    while (cantidad > capacidadMaxima) {
      eliminarPrimero();
    }
  }

  void eliminarPrimero() {
    if (cabeza == null) {
      return;
    }
    // La cabeza pasa a ser el siguiente nodo
    // El nodo viejo queda sin referencias y Processing libera su memoria solo
    cabeza = cabeza.siguiente;
    cantidad--;
  }

  RegistroEvento obtener(int indice) {
    if (indice < 0 || indice >= cantidad) {
      return null;
    }
    // No tengo indice directo, asi que camino nodo por nodo
    NodoEvento actual = cabeza;
    for (int i = 0; i < indice; i++) {
      actual = actual.siguiente;
    }
    return actual.dato;
  }

  void limpiar() {
    cabeza = null;
    cantidad = 0;
  }
}