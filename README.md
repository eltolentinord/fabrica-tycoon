# Ciudad Donut

Tycoon 3D en español para pantalla vertical. Gestiona tres locales desde el barrio, recorre sus áreas de trabajo y reinvierte las ventas en equipo, mesas y procesos de producción.

[![Barrio de Ciudad Donut](docs/capturas/ciudad.png)](docs/capturas/ciudad.png)

[Primera partida](docs/capturas/inicio.png) · [Tienda](docs/capturas/tienda.png) · [La Donutería](docs/capturas/donuteria.png) · [Heladería Pop](docs/capturas/heladeria.png) · [Chocolatería Real](docs/capturas/chocolateria.png) · [Horno](docs/capturas/horno.png) · [Batidora](docs/capturas/batidora.png) · [Prensa](docs/capturas/prensa.png)

## Abrir y jugar

El proyecto se ha probado con Godot 4.7 estable para Linux, GDScript y el renderizador Mobile. Importa `project.godot` en Godot y pulsa F5. También puedes arrancar desde la raíz del proyecto con estos comandos si tienes el ejecutable en el PATH.

```sh
godot --headless --import
godot --path .
```

1. Toca el edificio o la tarjeta de **La Donutería**. Arrastra el joystick para moverte. En ordenador también sirven WASD, las flechas y el ratón.
2. Cruza el arco hacia el maizal y recoge ocho mazorcas. La misión entrega $250. Con tu saldo inicial de $35 ya puedes construir la trituradora por $25 y abrir el mostrador por $10. Quédate en cada casilla para pagar. Si te apartas, conservas lo aportado.
3. Acerca el maíz a la trituradora. La masa espera en la bandeja hasta que tengas el horno de $120. Sigue la flecha amarilla. Las bandejas de entrada llevan el color del local y las de salida tienen un borde verde. Transporta la masa hasta el horno y las donas al mostrador. Recoge los billetes en la zona **Cobrar** y limpia las mesas para llevarte las propinas.
4. Toca una máquina para abrir sus mejoras. Usa el botón de zoom para alternar entre seguimiento cercano y vista amplia. **Mapa** te devuelve al barrio.
5. Desde el mapa, cambia de sucursal en **Tienda**, **Ayudantes** o **Mejoras**. En **Metas** puedes reclamar premios por ventas. **Más** da acceso al resumen del negocio y a los ajustes de gráficos, música y efectos.

## Estructura del proyecto

| Área | Archivos principales | Responsabilidad |
| --- | --- | --- |
| Barrio | [city_map.gd](scripts/city_map.gd), [city](scripts/city) | Cámara, selección de edificios, calles, tráfico, peatones y fachadas |
| Dirección del local | [main.gd](scripts/main.gd), [world](scripts/world) | Construcción, cultivos, mesas, coches, caja y montaje de cada turno |
| Arte de los locales | [shop_interior.gd](scripts/world/shop_interior.gd), [shop_art.gd](scripts/world/shop_art.gd), [bakery_line.gd](scripts/world/bakery_line.gd), [cold_line.gd](scripts/world/cold_line.gd) | Pavimentos, paredes, vitrinas, mesas, máquinas y piezas móviles |
| Producción | [machine.gd](scripts/machine.gd), [product_models.gd](scripts/world/product_models.gd), [item_stack.gd](scripts/utils/item_stack.gd) | Recetas, lotes, averías, piezas animadas y visualización del inventario |
| Personajes | [player.gd](scripts/player.gd), [helper.gd](scripts/helper.gd), [customer.gd](scripts/customer.gd), [counter.gd](scripts/counter.gd) | Control, reparto, cola, entrega y cobro |
| Economía y estado | [branch_economy.gd](scripts/economy/branch_economy.gd), [inventory.gd](scripts/economy/inventory.gd), [game_state.gd](scripts/autoload/game_state.gd) | Cálculo de ingresos, inventario por local, compras, guardado y preferencias |
| Interfaz | [ui](scripts/ui) | Paneles, indicadores, recompensas, joystick y transición de carga |
| Configuración | [Donas](data/factory_config.json), [Helados](data/branches/heladeria_2.json), [Chocolate](data/branches/chocolateria_3.json) | Precios, recetas, pedidos, misiones y casillas |

### Partidas

Se mantiene el nombre interno `La Donutería: Renacer del Barrio` para conservar la ubicación de `user://save.json`. El formato v3 admite los campos anteriores de la primera tienda. Al guardar, el juego escribe un archivo temporal y lo renombra después de comprobar la escritura. Si el JSON es ilegible o la versión es posterior, bloquea la escritura para proteger el original.

El dinero es común. Cada local conserva sus compras, aportaciones parciales, mejoras, misiones, metas, existencias, productos en manos del equipo, progreso y desgaste de las máquinas, caja y propinas pendientes. Se reconstruyen la posición de los actores y la cola al volver. Antes de probar una migración con una partida real, conviene guardar una copia.

## Verificación y empaquetado

En Linux, el ejecutable de Godot se selecciona con la variable `GODOT`. El script de pruebas crea un perfil temporal en `/tmp` y muestra su ruta para consultar los registros de cada escena.

```sh
GODOT=godot bash tests/run.sh
mkdir -p export
godot --headless --export-pack Android export/CiudadDonut.pck
godot --main-pack export/CiudadDonut.pck
```

El PCK se abre con Godot 4.7. El [perfil Android](export_presets.cfg) incluye los tres JSON que el juego lee en ejecución y excluye pruebas, capturas y referencias de arte. Para obtener una aplicación Android instalable se necesitan las plantillas de exportación, JDK, SDK, un identificador de aplicación definitivo y la firma correspondiente.

Para verificar los tres locales directamente dentro del PCK en Linux, usa la prueba externa con un perfil temporal.

```sh
CIUDAD_TEST=1 XDG_DATA_HOME="$(mktemp -d /tmp/ciudad-pck.XXXXXXXX)" \
  godot --headless --max-fps 60 --main-pack "$PWD/export/CiudadDonut.pck" --script "$PWD/tests/packed.gd"
```

Consulta el [informe de reconstrucción y pruebas](docs/INFORME.md) para conocer los criterios de diseño, las mediciones y las validaciones pendientes.
