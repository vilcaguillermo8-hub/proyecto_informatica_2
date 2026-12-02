# Planta Generadora Eólica Inteligente — Parte Arduino

Prototipo de micro planta eólica. Un Arduino UNO mide la tensión generada, el viento, la temperatura y la humedad, calcula corriente, potencia y energía, decide el estado de la planta (con una máquina de estados), muestra los datos en una pantalla OLED y se comunica en ambos sentidos con la interfaz de Processing por USB.

> **Alcance del prototipo:** se muestra el comportamiento de la planta hacia una carga (no la planta completa). La tensión generada y el viento se **simulan con dos potenciómetros**; la corriente y la potencia se **calculan** a partir de la tensión y de una carga conocida (330 Ω), no se miden.

**Integrantes:** Salinas Francisco · Spinoza Lucas · Vilca Javier — UTN FRM, Informática II.

---

## 1. Qué hace

En cada vuelta de `loop()` (sin `delay()`, nunca se bloquea) el Arduino:

1. Atiende las órdenes que llegaron desde Processing y contesta cada una (`ACK` / `ERR`).
2. Lee la tensión simulada (A0) y el viento simulado (A1). La tensión se filtra para que no parpadee.
3. Calcula corriente, potencia y energía acumulada sobre la carga.
4. Actualiza la máquina de estados y los LEDs.
5. Redibuja la pantalla OLED cada 500 ms.
6. Una vez por segundo envía una trama de texto a la PC.
7. Lee temperatura y humedad del DHT11 (como máximo una vez por segundo; entre lecturas conserva el último valor válido).

---

## 2. Componentes

| Componente | Función | Pin |
|---|---|---|
| Arduino UNO | Controlador | — |
| Potenciómetro 25 kΩ | Simula la tensión generada (0–5 V en el pin, el código la multiplica por 2: 0–10 V) | A0 (cursor) |
| Potenciómetro 10 kΩ | Simula el viento (0–28 m/s) | A1 (cursor) |
| DHT11 | Temperatura y humedad | D2 |
| Pantalla OLED SSD1306 128×64 (I2C) | Muestra estado y datos | SDA = A4, SCL = A5 |
| 3 LEDs + 3 resistencias de 220–330 Ω | Verde, amarillo, rojo | D8 / D9 / D10 |

## 3. Armado del circuito

1. **Potenciómetros:** extremos a 5 V y GND, cursor (pata del medio) a **A0** (tensión) y **A1** (viento).
2. **DHT11:** alimentación 5 V, GND y dato a **D2** (el módulo de 3 pines ya trae la resistencia pull-up; si es el sensor suelto de 4 patas, agregar 10 kΩ entre dato y 5 V).
3. **OLED:** VCC a 5 V, GND a GND, **SDA a A4**, **SCL a A5**.
4. **LEDs:** ánodo (pata larga) al pin, cada uno con su resistencia hacia GND.
5. **GND común** para todo.

![alt text](image.png)

La resistencia de carga de 330 Ω **no se conecta**: el programa la usa solo para calcular `I = V / R` y `P = V² / R` (constante `RESISTENCIA_CARGA_OHM` en `Config.h`).

---

## 4. Estados de la planta

| Estado | Valor | LED | Significado |
|---|---|---|---|
| ESPERA | 0 | ninguno | Tensión por debajo del mínimo |
| GENERANDO | 1 | verde (D8) | Generación normal |
| DERIVACION | 2 | amarillo (D9) | Tensión sobre el umbral de derivación |
| PROTECCION | 3 | rojo (D10) | Tensión máxima o temperatura crítica superadas, **o paro ordenado desde Processing** |

Los umbrales están en `Config.h` y son **provisorios**: `TENSION_MINIMA_V = 0.5`, `TENSION_DERIVACION_V = 4.0`, `TENSION_MAXIMA_V = 8.0`, `TEMPERATURA_CRITICA_C = 50.0`, `HISTERESIS_V = 0.2`, `HISTERESIS_TEMP_C = 2.0`. La histéresis evita que el estado parpadee cuando la tensión oscila cerca de un umbral: para subir de estado se pide llegar al umbral, para bajar se pide pasarse un margen.

El **paro** (`CMD:PARO`) tiene prioridad sobre todo: fuerza PROTECCION hasta que llega `CMD:REARME` (o `CMD:RESET`).

---

## 5. Pantalla OLED

Tres páginas, que se eligen con `CMD:PAGINA=n` desde Processing (teclas 1, 2 y 3):

| Página | Contenido |
|---|---|
| 0 — Resumen | Estado, tensión, corriente, potencia, energía, viento, temperatura, humedad, umbral y aviso de paro |
| 1 — Gráfico | Tensión de los últimos ~32 s (16 muestras, una cada 2 s) con la línea del umbral de derivación |
| 2 — Mensaje | Texto que mandó Processing con `CMD:MENSAJE=...` (hasta 21 caracteres) |

Si la OLED no está conectada o no responde, `pantalla.iniciar()` devuelve `false` y el resto del programa sigue funcionando sin pantalla.

---

## 6. Comunicación serie (9600 baudios)

### Arduino → PC: la trama (una línea por segundo)

```
HUM:48;VTO:8.5;POT:250;TMP:24;V:5.0;I:50;EST:1;ENE:4.17;UMB:4.0;PAR:0
```

| Clave | Variable | Unidad |
|---|---|---|
| HUM | Humedad | % |
| VTO | Velocidad del viento | m/s |
| POT | Potencia sobre la carga | mW |
| TMP | Temperatura | °C |
| V | Tensión en la carga | V |
| I | Corriente en la carga | mA |
| EST | Estado de la planta | 0 a 3 |
| ENE | Energía acumulada entregada a la carga | mWh |
| UMB | Umbral de derivación en uso | V |
| PAR | 1 si la planta está en paro, 0 si no | — |

### PC → Arduino: las órdenes

| Orden | Efecto |
|---|---|
| `CMD:UMBRAL=<V>` | Cambia el umbral de derivación (debe estar entre 0,5 y 8 V) |
| `CMD:PARO` | Fuerza el estado PROTECCION (parada de emergencia) |
| `CMD:REARME` | Sale del paro; vuelve el control automático |
| `CMD:RESET` | Vuelve a ESPERA, restaura el umbral, quita el paro y pone la energía en cero |
| `CMD:MENSAJE=<texto>` | Muestra el texto en la OLED (hasta 21 caracteres) |
| `CMD:PAGINA=<n>` | Elige la página de la OLED (0, 1 o 2) |

### Arduino → PC: la confirmación de cada orden

| Respuesta | Significado |
|---|---|
| `ACK:<orden>` | La orden se aplicó |
| `ERR:<orden>` | Se entendió pero el valor no sirve (por ejemplo `ERR:UMBRAL`, `ERR:PAGINA`) |
| `ERR:ORDEN` | Empezaba con `CMD:` pero no se reconoció o traía un valor inválido |

> Solo puede haber un programa usando el puerto COM a la vez: cerrar el Monitor Serie del IDE antes de abrir Processing (y antes de cargar el programa).

---

## 7. Fórmulas

| Magnitud | Fórmula |
|---|---|
| Tensión (V) | `ADC × 5,0 / 1023 × 2` (el 2 es el factor del potenciómetro de 25 kΩ: 0–5 V en el pin = 0–10 V simulados) |
| Corriente (mA) | `V / R × 1000`, con R = 330 Ω |
| Potencia (mW) | `V² / R × 1000` |
| Energía (mWh) | `mWh += potencia (mW) × Δt (ms) / 3 600 000`, una vez por segundo |
| Viento (m/s) | `ADC / 1023 × 28` (potenciómetro) |
| Potencia teórica del viento (mW) | `0,5 × 0,59 × 1,225 × π × 0,25² × v³ × 1000` (límite de Betz, radio de rotor 0,25 m) |

---

## 8. Estructura del código

```
arduino/planta_eolica/
├── planta_eolica.ino         Programa principal: solo setup() y loop()
├── Config.h                  Pines, constantes y umbrales
├── Sensores.h / .cpp         SensorTension, SensorViento
├── SensorAmbiente.cpp        SensorAmbiente: temperatura y humedad (DHT22 o DHT11)
├── Aerogenerador.h / .cpp    Cálculo de corriente, potencia, energía y potencia teórica
├── MaquinaEstados.h / .cpp   Estados, umbrales con histéresis, paro y LEDs
├── ComunicacionSerie.h / .cpp  Envío de la trama, lectura de órdenes y ACK/ERR
└── Pantalla.h / .cpp         Pantalla OLED: resumen, gráfico y mensaje
```

Cada módulo es una clase con su declaración en el `.h` (el "contrato") y su lógica en el `.cpp`. El `.ino` solo une las piezas. Los constructores solo guardan datos; todo lo que toca hardware se hace en `iniciar()`, que se llama desde `setup()`.

Contenedores de datos: arreglo circular de 16 muestras en `Pantalla` (gráfico de la OLED).

---

## 9. Cómo compilar y cargar

1. Abrir `planta_eolica.ino` con el IDE de Arduino (los demás archivos se cargan solos si están en la misma carpeta).
2. Si se usa el DHT22 en lugar del DHT11, cambiar `TIPO_DHT` a 22 en `Config.h`.
3. Instalar desde el Gestor de Bibliotecas: **DHT sensor library**, **Adafruit Unified Sensor**, **Adafruit SSD1306** y **Adafruit GFX Library**.
4. Seleccionar placa **Arduino Uno** y el puerto correcto.
5. Cerrar el Monitor Serie y cargar el sketch.
6. Cerrar el Monitor Serie (si se abrió) y abrir la interfaz de Processing.

### Si algo no anda

- **La OLED no enciende:** probar `PANTALLA_DIRECCION_I2C = 0x3D` en `Config.h`; revisar SDA en A4 y SCL en A5.
- **El programa se queda trabado al arrancar:** el bus I2C puede haber quedado bloqueado tras un reinicio. Desenchufar el USB, desconectar el VCC de la OLED unos segundos y volver a conectar.
- **Poca memoria:** el buffer de la OLED ocupa 1 KB de los 2 KB del UNO. Si el Arduino se reinicia solo, bajar `MUESTRAS_HISTORIAL` en `Config.h`.

---

## 10. Limitaciones y mejoras futuras

- La tensión y el viento son potenciómetros; con un generador y un anemómetro reales se mediría el comportamiento verdadero.
- La corriente se calcula (I = V/R); con un sensor de corriente (por ejemplo ACS712) se mediría de verdad.
- No se miden las RPM del rotor (haría falta un sensor en el eje, por ejemplo Hall o fotointerruptor).
- Los umbrales deben calibrarse con el generador real.
- La planta completa alimentaría una batería con un sistema de carga controlado.
- Se planea el armado de una maqueta para un prototipo más completo.

---

## Referencias

Basado en el TFG *Diseño y construcción de un aerogenerador de laboratorio y control mediante Arduino* (Universidad de Jaén, 2023).
