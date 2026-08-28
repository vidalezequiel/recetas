# App Recetas

La carpeta contiene dos proyectos locales:

- `recetas-mobile`: aplicación móvil Android/iOS en Flutter.
- `recetas-admin`: portal local para cargar y administrar recetas.
- `recetas-api`: API Laravel y base de datos local de recetas.

## Abrir la aplicación móvil

Hacer doble clic en `ABRIR_APP_ANDROID.bat`. Se abrirán Android Studio, el teléfono virtual y la aplicación.

## Abrir el portal de recetas

Hacer doble clic en `ABRIR_PORTAL.bat`. Se encenderá la API Laravel y, después de unos segundos, se abrirá `http://localhost:3000` en el navegador.

El portal permite crear, editar, publicar, buscar y eliminar recetas; cargar una fotografía; revisar ingredientes; y exportar o importar un respaldo JSON.

## Importante sobre esta etapa

Todo funciona localmente. El portal guarda altas, ediciones y eliminaciones en Laravel/SQLite. La aplicación consulta las recetas publicadas desde esa API y conserva datos de demostración como respaldo cuando el servidor está apagado.

La próxima etapa será crear el backend, PostgreSQL y el panel desplegado para que las recetas cargadas aparezcan automáticamente en la app.
