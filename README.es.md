# KDE Layout Switch

[English](README.md) · [Português](README.pt-BR.md) · Español

![La ventana Panel Layout con los cuatro diseños, sobre un escritorio con el diseño Moderno](assets/screenshot.webp)

Cambia los paneles de tu KDE Plasma 6 con un clic. Elige uno de 4 diseños listos, aplícalo y vuelve a tus propios paneles cuando quieras. También puedes exportar tus paneles a un archivo e importar diseños que otras personas compartieron.

## Instalación

Necesitas KDE Plasma 6 (Plasma 5 no funciona). Sin root.

```sh
git clone https://github.com/dmpmuniz/kde-layout-switch.git
cd kde-layout-switch
./install.sh
```

Luego abre **Panel Layout** desde el menú de aplicaciones, elige un diseño y pulsa **Aplicar**. **Restaurar** devuelve tus propios paneles.

Para actualizar, ejecuta `git pull` y `./install.sh` otra vez. Para quitarlo, ejecuta `./install.sh --uninstall` (conserva tus copias de seguridad) o `./install.sh --purge` (también las borra).

## Los diseños

| Nombre | Qué obtienes |
|---|---|
| **Moderno** | Barra superior y un dock flotante abajo. Inspirado en GNOME. |
| **Clásico** | Un panel abajo. |
| **Dock lateral** | Barra superior y un dock a la izquierda, con lanzador a pantalla completa. Inspirado en Ubuntu. |
| **Compacto** | Un panel delgado arriba. |

Solo cambian los paneles y sus widgets. Tu tema, iconos, colores, fondo de pantalla y widgets del escritorio quedan como están.

## Comparte tu diseño

- **Exportar** guarda tus paneles actuales en un archivo `.json`. Envíalo a quien quieras.
- **Importar** añade un archivo compartido como una nueva tarjeta. Selecciónala y pulsa **Aplicar**.

El archivo solo contiene la disposición de los paneles, nunca datos personales como tu nombre de usuario, rutas de archivos o fondo de pantalla. Son solo datos: nunca se ejecuta.

## Bueno saber

- **Aplicar reemplaza todos tus paneles, en todas las pantallas.** Restaurar los devuelve. Plasma no se reinicia, así que las aplicaciones abiertas siguen abiertas.
- La ventana sigue el idioma del sistema: inglés, portugués, español, alemán o francés. Los textos en español, alemán y francés se tradujeron con IA y aún no los han revisado hablantes nativos; las correcciones son bienvenidas en [translations.js](plasmoid/contents/ui/translations.js).
- Probado en Fedora 45 y Debian 13 (Plasma 6.3). Otras distros con Plasma 6 deberían funcionar, pero no se han probado. Si algo falla, abre un issue.

## Línea de comandos

```sh
kde-layout-switch                  # abre la ventana
kde-layout-switch --list           # lista los diseños
kde-layout-switch modern-dock      # aplica uno
kde-layout-switch --restore        # deshace el último cambio
```

La referencia completa, con cada diseño en detalle, está en [DETAILS.md](DETAILS.md) (en inglés).

## Licencia

GPL-2.0. Consulta [LICENSE](LICENSE).
