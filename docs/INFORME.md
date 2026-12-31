# Ciudad Donut · Informe de reconstrucción

[Guía de juego y ejecución](../README.md) · [Ciudad](capturas/ciudad.png) · [Primera partida](capturas/inicio.png) · [Tienda](capturas/tienda.png)

## Auditoría y decisiones

El proyecto inicial ya tenía un núcleo jugable en Godot, tres configuraciones de negocio, modelos GLB articulados, efectos de sonido, música y guardado. Se conservaron esos recursos y las actividades específicas de cada sucursal. La referencia de diseño fue [Pizza Ready en Google Play](https://play.google.com/store/apps/details?id=io.supercent.pizzaidle) para la lectura de los recorridos, el ritmo de atención y la progresión visible. La ciudad, sus edificios y las piezas nuevas se construyeron en el proyecto.

| Hallazgo | Cambio aplicado |
| --- | --- |
| El mapa dependía de una imagen estática | Barrio ortográfico en 3D con zonas táctiles proyectadas, fachadas que evolucionan y acercamiento al entrar |
| Las compras y el rendimiento de otros locales eran difíciles de seguir | Menús por sucursal, coste pendiente, requisitos, producción estimada por minuto y metas de ventas |
| La masa sin horno podía ocupar las manos del jugador | Se retiene en la bandeja y se recupera allí al cargar una partida antigua. La primera cosecha financia el horno |
| Una salida casi llena podía perder parte del lote | Se comprueba que quepa el lote completo antes de consumir ingredientes |
| La cola y el tránsito por las mesas podían bloquear el regreso a la calle | Correcciones de rutas, espacios de acceso y orden de los estados de entrega, comedor y salida |
| Las existencias y los cobros pendientes podían desaparecer al volver | Serialización del inventario de cada local y restauración de bandejas, máquinas, caja y propinas |
| Las pilas de alimentos repetían nodos y superficies | Una malla compartida por tipo, grupos estáticos y pilas con instancias reutilizables |
| Las escenas de demostración no permitían verificar una partida completa | Perfiles de prueba independientes, recorridos repetibles y galería renderizada por Godot |

## Dirección artística y recursos

La vista general usa cámara ortográfica, luz cálida, sombras suavizadas y edificios de silueta reconocible. Una rosquilla, un cono y una corona identifican los negocios a distancia. Los elementos grandes se leen por su contorno. Los botones y paneles usan Lato Black y Bold sobre crema `#FFF9E8`, texto ciruela `#492939`, fresa `#ED4269`, verde `#0DA971` y dorado `#FFBA32`. El modo rápido reduce el coste de renderizado y apaga las sombras del barrio.

El distrito incluye cruces, aceras, casas, farolas, árboles, fuente animada, seis coches y ocho peatones. El mapa cambia el aspecto de cada fachada al abrir, renovar y alcanzar el nivel 11. El interior incorpora puntos de entrega, mostrador, terminal, marcas para la cola y zona de mesas. Los dependientes usan el uniforme del local. La entrega se coordina con un giro hacia el cliente.

| Local | Identidad y línea jugable |
| --- | --- |
| [La Donutería](capturas/donuteria.png) | Toldo rosa, rosquilla con confites y arco del maizal. La trituradora produce masa, el horno prepara donas y las siguientes estaciones añaden glaseado y decoración |
| [Heladería Pop](capturas/heladeria.png) | Quiosco de tonos turquesa, cono, fresas y control del frío. Prensa de pulpa, batidor, plato giratorio, baño de chocolate y dispensador de toppings |
| [Chocolatería Real](capturas/chocolateria.png) | Torres, corona, granate y oro. Recolección de cacao, tostado, [prensa de barras](capturas/prensa.png), bombones y estuches de regalo |

Se verificó la disponibilidad de Sculpta en el entorno local y el catálogo de integraciones. No se encontró un acceso utilizable. Se emplearon GDScript, primitivas, ArrayMesh y MultiMesh en Godot. Los scripts de geometría están en [city](../scripts/city), [cold_line.gd](../scripts/world/cold_line.gd), [cashier.gd](../scripts/world/cashier.gd) y [product_models.gd](../scripts/world/product_models.gd). Se aprovecharon los modelos, esqueletos, animaciones, tipografías y audios originales del repositorio, incluidos los equipos de cacao y la prensa de fresas. Las nuevas piezas procedurales se generan al cargar la escena. No se usaron Sculpta ni Blender para producirlas.

## Economía y progreso

- El juego conserva el maíz y el horno de la receta original. Los tres locales tienen cuatro estaciones cada uno. Las mejoras individuales añaden un 15 % de velocidad, una unidad de capacidad o un 10 % de valor. La formación modifica el ritmo y la carga del equipo.
- Los precios de apertura de Heladería Pop y Chocolatería Real son $44 000 y $440 000. Corresponden a 400 productos de la gama superior del negocio anterior a precio base. Con dos locales abiertos se aplica un 15 % adicional a las ventas y con tres, un 35 %.
- Además de las misiones, cada sucursal tiene premios únicos a las 5, 20, 60, 150, 350 y 700 unidades vendidas. La moneda es común.
- En el local activo, los ingredientes se transportan, las máquinas consumen insumos, los clientes hacen pedidos y el dinero se recoge en caja. Los ayudantes pueden completar el recorrido desde la cosecha hasta la venta.
- Fuera del local, [el cálculo del turno](../scripts/economy/branch_economy.gd) limita el caudal por la receta, la producción anterior y la demanda. Toma el mejor rendimiento vendible de la línea, considera las averías y aplica un factor de actividad según plantilla y formación. Es una estimación que excluye eventos temporales. El local jugado queda fuera del abono delegado. El tiempo sin conexión computa hasta dos horas.

## Pruebas realizadas

Entorno de referencia con Godot 4.7 estable para Linux. La batería completa de [tests/run.sh](../tests/run.sh) terminó con código de salida 0. Los perfiles de prueba se generan bajo `/tmp`. Se usaron entradas táctiles simuladas, estados preparados y avances de física controlados.

| Prueba | Resultado de la ejecución final |
| --- | --- |
| [Recorrido](../tests/journey.gd) | 0 fallos. Tienda, entrada mediante tarjeta, zoom, joystick, cruce del arco, cosecha, construcción, compra táctil en máquina, regreso con carga y compra desde el mapa |
| [Integración](../tests/check_run.gd) | 0 fallos. Paneles, ajustes, cobro único, carga de partida anterior, límite sin conexión, 12 máquinas, lotes, servicio, dos ampliaciones por local y recuperación de caja, inventario y propinas |
| [Turnos autónomos](../tests/shift.gd) | 0 fallos. Con cuatro ayudantes, inventario vacío y jugador quieto, primera venta a los 29, 31 y 49 segundos simulados respectivamente en donas, helados y chocolate |
| [Servicio con cola](../tests/rush.gd) | 0 fallos. Ocho pedidos y ocho salidas por local. Las 4, 4 y 5 mesas disponibles recibieron propina. Se corrigió una transición que a 30 pasos de física por segundo podía saltar el comedor |
| Exportación | Paquete PCK de 5,1 MiB con los tres JSON. Se cargaron por separado la ciudad y el interior desde el paquete fuera del árbol del proyecto, sin errores de carga |

La integración se ejecutó a 360 × 800. También se comprobó la disposición a 768 × 1024 con el bucle de dibujo desactivado en GL Compatibility. En esa comprobación, el controlador virtual avisó de que no podía modificar la sincronización vertical. Las imágenes de esta carpeta proceden de [gallery.gd](../tests/gallery.gd) a 432 × 936 mediante Vulkan Mobile con Mesa llvmpipe. Las capturas de los locales desarrollados usan compras e inventario preparados para inspeccionar la producción.

### Carga gráfica del paquete

En la primera ejecución gráfica del PCK, el entorno Linux carecía de la extensión Vulkan de superficie y Godot recurrió a OpenGL. Al seleccionar explícitamente el controlador de Mesa llvmpipe, ambas escenas se cargaron con Vulkan 1.4.318 en modo Mobile. El registro detallado del interior mostró 17 conversiones de texturas RGB8 a RGBA8 por compatibilidad con ese controlador. Queda por medir el coste de carga y memoria con el controlador del teléfono objetivo.

### Coste de dibujo

Muestras de un fotograma frente al mostrador con cuatro máquinas, cuatro ayudantes y tres clientes preparados. Se comparó el mismo escenario antes y después de agrupar las mallas de los productos. Las animaciones y la visibilidad afectan al recuento.

| Local | Llamadas de dibujo antes | Después | Reducción aproximada |
| --- | ---: | ---: | ---: |
| La Donutería | 538 | 400 | 26 % |
| Heladería Pop | 637 | 453 | 29 % |
| Chocolatería Real | 768 | 437 | 43 % |

La ciudad registró 176 llamadas y unas 200 500 primitivas. El inicio del primer local registró 222 llamadas. Estas cifras describen las escenas muestreadas. El renderizado por software impide extrapolar los FPS, el consumo de batería o la temperatura de un móvil.

## Pendientes antes de publicar

1. Preparar el SDK, JDK y las plantillas de Android, fijar la identidad de la aplicación, firmar el paquete y comprobar instalación y actualización con datos reales.
2. Medir tiempo por fotograma, memoria y temperatura en terminales modestos. Validar multitáctil, márgenes de pantalla, pausa, reanudación y audio con altavoces. El controlador Dummy permitió probar los buses y el silenciamiento, pero no la mezcla audible.
3. Observar sesiones largas con distintas distribuciones de mesas, colas, ayudantes y coches. Las rutas ensayadas terminaron correctamente. Queda por descartar cualquier intersección ocasional en el resto de combinaciones.
4. Medir con jugadores los tiempos de desbloqueo y comparar los ingresos delegados con turnos reales de varias duraciones. Ajustar precios y recompensas con esos datos.
