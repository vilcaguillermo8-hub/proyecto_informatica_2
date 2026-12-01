# Planta Generadora Eólica Inteligente con Arduino

Proyecto integrador de Informática II - UTN FRM

## Integrantes
- Salinas Francisco
- Spinoza Lucas
- Vilca Javier

## Descripción

Prototipo de una micro-planta eólica con control inteligente basado en Arduino. El proyecto **simula las mediciones de las variables más importantes de una planta eólica** y muestra cómo un sistema de control las interpreta, decide en qué estado se encuentra la planta y se lo informa al operador.

Un Arduino UNO adquiere o simula las variables, las procesa con una máquina de estados y las muestra en una pantalla OLED y en tres LEDs. Una interfaz en Processing, en la PC, recibe los datos, los presenta, los registra y permite enviar órdenes de vuelta a la planta (comunicación en ambos sentidos).

### Alcance del prototipo

Este es un prototipo de simulación: **no se llegó a conectar un aerogenerador real, ni baterías, ni sensores reales de tensión o corriente.** Lo que se hace en cada caso es:

| Variable | Cómo se obtiene en el prototipo |
|---|---|
| Tensión generada | Simulada con un potenciómetro de 25 kΩ (0 a 10 V) |
| Velocidad del viento | Simulada con un potenciómetro de 10 kΩ (0 a 28 m/s) |
| Corriente y potencia | **Calculadas** a partir de la tensión y de una carga resistiva conocida de 330 Ω (`I = V/R`, `P = V²/R`) |
| Energía entregada | Calculada integrando la potencia en el tiempo |
| Temperatura y humedad | **Medidas de verdad** con un sensor DHT11 |

El objetivo es mostrar el comportamiento del sistema de control, no la generación de energía en sí. Con un generador real, baterías y sensores de tensión y corriente, el mismo programa serviría de base para gestionar la carga.

## Qué buscamos mostrar

- **Medición y simulación de variables clave de una planta eólica:** tensión, corriente, potencia, energía, velocidad del viento, temperatura y humedad.
- **Control inteligente mediante una máquina de estados** que decide la situación de la planta según la tensión y la temperatura, con histéresis para evitar oscilaciones:
  - *ESPERA*: sin generación suficiente (sin LED).
  - *GENERANDO*: funcionamiento normal (LED verde).
  - *DERIVACIÓN*: sobra energía, se deriva el excedente (LED amarillo).
  - *PROTECCIÓN*: tensión o temperatura peligrosas, o paro manual (LED rojo).
- **Comunicación bidireccional Arduino ↔ PC:** el Arduino envía una trama de datos por segundo y Processing puede mandar órdenes (cambiar el umbral de derivación, parada de emergencia y rearme, reiniciar, escribir un mensaje en la pantalla, cambiar la página). El Arduino confirma cada orden (`ACK`) o la rechaza (`ERR`).
- **Visualización local y remota:** pantalla OLED en la planta (resumen, gráfico de tensión y mensajes) e interfaz gráfica en la PC.
- **Registro de eventos** en una bitácora que se guarda en archivo, y un gráfico del estado general calculado con un método numérico (Euler).

## Estructura

- `arduino/`: código del microcontrolador (Arduino UNO). Cada módulo es una clase con su declaración en un `.h` y su lógica en un `.cpp`: sensores, aerogenerador, máquina de estados, comunicación serie y pantalla OLED. Ver `arduino/planta_eolica/README.md` para el detalle del circuito, el protocolo y las fórmulas.
- `processing/`: interfaz gráfica en la PC. Muestra las variables, la bitácora de eventos (lista enlazada), el gráfico del estado general y los controles para enviar órdenes al Arduino. Ver el `README.md` de esa carpeta.

## Cómo ejecutarlo

1. Armar el circuito y cargar `arduino/planta_eolica/planta_eolica.ino` con el IDE de Arduino (instrucciones y librerías necesarias en el README de esa carpeta).
2. Cerrar el Monitor Serie del IDE (solo un programa puede usar el puerto a la vez).
3. Abrir la interfaz de Processing y ejecutarla. Si no detecta la placa, funciona igual con datos simulados.

## Limitaciones y trabajo futuro

- Reemplazar el potenciómetro de tensión por un generador real con su rectificación, y el de viento por un anemómetro.
- Medir la corriente con un sensor (por ejemplo ACS712) en lugar de calcularla.
- Incorporar baterías y un sistema de carga controlado, de modo que la planta alimente un acumulador.
- Medir las RPM del rotor.
- Recalibrar los umbrales de la máquina de estados con el generador real.