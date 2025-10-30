# GitHub Actions Workflows

Este directorio contiene los workflows de GitHub Actions para automatizar la construcción y actualización de las imágenes Docker.

## Workflows Disponibles

### 1. `docker-build.yml` - Build Principal
**Trigger**: Push a `main`/`master`, tags `v*`, o pull requests

Construye y publica las imágenes Docker cuando hay cambios en el código fuente:
- Construcción multi-arquitectura (amd64/arm64)
- 4 variantes: default, alpine, fpm, chromium
- Tags: `8.3`, `8.3-{variant}`, `latest`

### 2. `docker-rebuild-security.yml` - Actualizaciones de Seguridad Semanales
**Trigger**: Todos los domingos a las 2:00 AM UTC (o manual con `workflow_dispatch`)

Reconstruye todas las imágenes semanalmente para incluir:
- Parches de seguridad del sistema operativo (Debian)
- Actualizaciones de seguridad de paquetes
- Sin cambios en las versiones mayores

**Características**:
- `no-cache: true` - Fuerza reconstrucción completa
- Tags adicionales con timestamp: `8.3-YYYYMMDD`
- Actualiza los tags principales (`8.3`, `latest`)

### 3. `docker-rebuild-monthly.yml` - Actualizaciones Completas Mensuales
**Trigger**: Primer día de cada mes a las 3:00 AM UTC (o manual con `workflow_dispatch`)

Reconstruye todas las imágenes mensualmente para incluir:
- Todas las actualizaciones de seguridad
- Actualizaciones de paquetes del sistema
- Últimas imágenes base de PHP y Composer
- Últimas versiones de dependencias

**Características**:
- `no-cache: true` - Fuerza reconstrucción completa
- `pull: true` - Obtiene las últimas imágenes base
- Tags adicionales: `8.3-YYYYMM` y `8.3-YYYYMMDD`
- Actualiza los tags principales (`8.3`, `latest`)
- Resumen detallado de la reconstrucción

## Estrategia de Tags

### Tags Principales
- `8.3`, `8.3-alpine`, `8.3-fpm`, `8.3-chromium` - Siempre apuntan a la última versión
- `latest` - Apunta a la última versión de la variante default

### Tags con Timestamp
- `8.3-YYYYMMDD` - Build específico del día (ej: `8.3-20250130`)
- `8.3-YYYYMM` - Build mensual (ej: `8.3-202501`)

Esto permite:
1. **Reproducibilidad**: Usar un tag con fecha específica
2. **Rollback**: Volver a una versión anterior si hay problemas
3. **Actualizaciones automáticas**: Usar tags principales para obtener las últimas actualizaciones

## Ejecución Manual

Todos los workflows pueden ejecutarse manualmente desde GitHub:

1. Ve a **Actions** en tu repositorio
2. Selecciona el workflow deseado
3. Haz clic en **Run workflow**
4. Selecciona la rama y confirma

## Mejoras de Seguridad Implementadas

Los scripts de instalación (`packages.sh` y `extensions.sh`) ahora incluyen:

```bash
apt-get upgrade -y        # Actualiza todos los paquetes a sus últimas versiones
apt-get autoremove -y     # Elimina paquetes innecesarios
apt-get clean             # Limpia caché de apt
```

Esto asegura que cada rebuild incluye:
- Últimos parches de seguridad de Debian
- Últimas versiones de librerías del sistema
- Imagen optimizada en tamaño

## Monitorización

Para verificar que las reconstrucciones funcionan correctamente:

1. **GitHub Actions**: Revisa los logs en la pestaña Actions
2. **Docker Hub**: Verifica las fechas de actualización en [abkrim/laravel-gitlab-ci](https://hub.docker.com/r/abkrim/laravel-gitlab-ci)
3. **Tags**: Confirma que los tags con timestamp se están creando

## Recomendaciones de Uso

### Para Desarrollo
```yaml
# Usa el tag principal para obtener actualizaciones automáticas
image: abkrim/laravel-gitlab-ci:8.3
```

### Para Producción
```yaml
# Usa un tag con fecha para reproducibilidad
image: abkrim/laravel-gitlab-ci:8.3-20250130
```

### Para CI/CD Crítico
```yaml
# Usa un tag mensual para balance entre estabilidad y actualizaciones
image: abkrim/laravel-gitlab-ci:8.3-202501
```

## Mantenimiento

- **Semanal**: Revisa los logs del workflow de seguridad
- **Mensual**: Verifica el summary del rebuild completo
- **Trimestral**: Evalúa si es necesario actualizar versiones mayores (PHP, Node, etc.)

## Troubleshooting

### El workflow falla en el build
1. Revisa los logs en GitHub Actions
2. Verifica que los secrets estén configurados (`DOCKER_USERNAME`, `DOCKER_PASSWORD`)
3. Comprueba que Docker Hub sea accesible

### Las imágenes no se actualizan
1. Verifica que el workflow se ejecutó correctamente
2. Confirma que `push: true` está habilitado
3. Revisa los permisos de Docker Hub

### Las imágenes son muy grandes
1. Los workflows incluyen `apt-get clean` y `autoremove`
2. Considera usar la variante `alpine` para imágenes más pequeñas
3. Revisa si hay capas innecesarias en los Dockerfiles
