# La Donutería — Documentación del Proyecto

## 1. ¿Qué es la app?
**La Donutería: Renacer del Barrio** es un juego móvil vertical (`720x1280`, orientación portrait) desarrollado en **Godot 4.7.2** (GDScript tipado, renderer `mobile`) con estética **3D low-poly** y cámara ortográfica isométrica. La historia sigue la reconstrucción de una pequeña tienda: el jugador recupera la producción, abre el mostrador y devuelve clientes al barrio.

El jugador controla a un operario mediante un **joystick virtual táctil** para recolectar harina, procesarla en máquinas, vender masa y donas en el mostrador a clientes que hacen fila, recoger el dinero físico y reinvertirlo en nuevas máquinas, mejoras, empleados y cintas automáticas. La masa se puede vender para financiar el horno y evitar un bloqueo al inicio de la partida.

---

## 2. Mecánicas implementadas

- **Personaje y control táctil**: Joystick virtual en la mitad inferior izquierda ([virtual_joystick.gd](scripts/ui/virtual_joystick.gd)) adaptado automáticamente a los ejes isométricos de la cámara ([player.gd](scripts/player.gd)). El personaje apila los productos en su espalda con rebote y tiene colisión física contra máquinas, mostrador y vallas.
- **Casillas de compra (`BuyPad`)**: Áreas en el suelo ([buy_pad.gd](scripts/buy_pad.gd)) que descuentan dinero progresivamente mientras el jugador está encima, guardan el pago parcial si se queda sin dinero y desaparecen con animación al llegar a `$0` (con vibración háptica, monedas voladoras y sonido).
- **Elección de tipo de máquina**: Las casillas de tipo `"choice"` abren un selector táctil en el HUD para elegir entre variantes (ej. *Cortadora Turbo*, *Prensa Robusta*, *Forja Directa*).
- **Máquinas configurables, desgaste y reparación**: Todas las máquinas comparten [machine.tscn](scenes/machine.tscn) y [machine.gd](scripts/machine.gd). Tienen barra de progreso 3D, barra de vida 3D, desgaste al producir y estado de avería (`¡REPARAR! $X`) reparable al acercarse.
- **Mostrador y clientes con pooling**: El mostrador ([counter.gd](scripts/counter.gd)) recibe productos y acumula billetes físicos en el suelo. Los clientes ([customer.gd](scripts/customer.gd)) usan un pool reutilizable de hasta `30` instancias y caminan por waypoints hacia la cola.
- **Automatización (Ayudante vs. Puente automático)**:
  - **Ayudante** ([helper.gd](scripts/helper.gd)): NPC más económico (`$1,150`) que camina lento llevando pocos objetos.
  - **Puente / Cinta automática** ([conveyor_bridge.gd](scripts/conveyor_bridge.gd)): Cuesta el triple (`$3,450`), rodea las máquinas con rutas ortogonales (sin atravesarlas) y mueve paquetes continuamente con animación de franjas.
- **Flecha guía 3D, guardado y modo offline**:
  - Flecha 3D que apunta al objetivo prioritario (máquina rota, casilla comprable, billetes por cobrar, entrega o recogida).
  - Guardado automático en `user://save.json` ([game_state.gd](scripts/autoload/game_state.gd)) con soporte de ciclo de vida Android (`NOTIFICATION_APPLICATION_PAUSED` / `RESUMED`) y pantalla de ganancias offline (máx. 2 horas).
  - Botón **Reiniciar** en el HUD para empezar desde cero en cualquier momento.
- **Campaña de bienvenida**: seis objetivos narrativos guían la primera producción, la apertura de la tienda y la primera venta de donas. Los cambios de objetivo entran con una animación breve.
- **Movimiento con respuesta visual**: el personaje reproduce animaciones de locomoción y suma un balanceo sutil al caminar, con inclinación al cargar productos.

---

## 3. Progresión narrativa

La introducción se divide en tres capítulos: reunir el primer ingrediente y construir la mezcladora; abrir la tienda y financiar el horno con ventas de masa; hornear y entregar la primera dona. La configuración de productos, clientes, máquinas y precios vive en `data/factory_config.json`.

## 4. Estructura del proyecto

```text
fabrica_tycoon/
├── project.godot                  # Configuración 720x1280, móvil, autoload GameState
├── data/
│   └── factory_config.json        # Datos: items, máquinas, variantes, precios y progresión
├── scenes/
│   ├── main.tscn                  # Escena principal (cámara, luz, suelo, valla, pools)
│   ├── player.tscn                # Personaje cápsula y punto de carga
│   ├── buy_pad.tscn               # Casilla de compra
│   ├── machine.tscn               # Máquina genérica (entrada, salida, vida, reparación)
│   ├── counter.tscn               # Mostrador y zona de cobro físico
│   ├── customer.tscn              # Cliente reutilizable (pooling)
│   ├── helper.tscn                # Ayudante automático (NPC)
│   └── ui/
│       └── virtual_joystick.tscn  # Joystick virtual táctil
└── scripts/
    ├── autoload/game_state.gd     # Estado global, señales, guardado JSON y offline
    ├── ui/
    │   ├── hud.gd                 # HUD (dinero, carga, selector de máquina, popup offline)
    │   └── virtual_joystick.gd    # Lógica táctil del joystick
    ├── utils/sound_fx.gd          # Generador procedural de sonidos placeholder
    ├── main.gd                    # Orquestador de la escena, vallas, clientes y flecha guía
    ├── player.gd                  # Movimiento isométrico y pila en espalda
    ├── buy_pad.gd                 # Pago progresivo y desbloqueo
    ├── machine.gd                 # Producción, desgaste y reparación
    ├── counter.gd                 # Stock de venta y billetes en suelo
    ├── customer.gd                # Estados de fila y compra
    ├── helper.gd                  # IA simple de transporte
    └── conveyor_bridge.gd         # Rutas ortogonales y animación de cinta/paquetes
```

---

## 5. Cómo se trabaja en el proyecto

1. **Balanceo y progresión sin tocar código**:
   - Edita [data/factory_config.json](data/factory_config.json) para cambiar precios, tiempos de proceso, desgaste, colores, posiciones o añadir nuevas máquinas y casillas.
2. **Ejecutar y depurar el juego**:
   - **Desde terminal**:
     ```bash
     godot --path /home/cesardev/Downloads/juego/fabrica_tycoon
     ```
   - **Desde el Editor de Godot**: abre `project.godot` y presiona `F5`.
   - **Desde el asistente**: pide *"ejecuta el proyecto"* para lanzarlo vía MCP y revisar errores en consola.
3. **Reiniciar datos guardados**:
   - Usa el botón **Reiniciar** arriba a la izquierda en el juego, o elimina `~/.local/share/godot/app_userdata/Fabrica Tycoon/save.json`.

---

## 6. Herramientas y MCPs configurados

Los servidores MCP están configurados en `~/.gemini/config/mcp_config.json`:

| Herramienta / MCP | Qué hace | Cómo se usa |
| :--- | :--- | :--- |
| **Godot Engine** (`4.7.2`) | Motor del juego y exportación Android | `/home/cesardev/.local/bin/godot` |
| **Godot MCP** (`@coding-solo/godot-mcp`) | Permite al agente crear escenas, agregar nodos, ejecutar el juego y leer la consola de errores | Activo automáticamente al iniciar sesión |
| **Blender** (`5.3.0` Flatpak) | Modelado 3D low-poly para reemplazar mallas placeholder por `.glb` | Configurado con backend `OPENGL` (evita pantalla negra en Intel HD 5500) |
| **Blender MCP** (`mcp-for-blender`) | Permite al agente crear y modificar modelos 3D directamente en Blender | En Blender: presionar `N` → pestaña **MCP** → activar servidor (puerto `9876`) |
| **Kaggle MCP** | Acceso a datasets y recursos de Kaggle | Configurado vía endpoint remoto en `mcp_config.json` |

> **Nota:** Cada vez que se agrega un nuevo servidor a `mcp_config.json` (como Blender MCP), es necesario recargar los servidores MCP desde **Additional Options (...) > MCP Servers** o abrir una nueva conversación para que sus herramientas queden activas.

