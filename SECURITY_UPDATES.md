# Sistema de Actualizaciones Automáticas de Seguridad

Este documento describe el sistema implementado para mantener las imágenes Docker actualizadas con los últimos parches de seguridad.

## Problema Resuelto

**Antes**: Las imágenes Docker se construían solo cuando había cambios en el código. Los paquetes del sistema operativo y dependencias quedaban desactualizados, dejando vulnerabilidades de seguridad sin parchear.

**Ahora**: Las imágenes se reconstruyen automáticamente en dos ciclos:
- **Semanal**: Parches de seguridad críticos
- **Mensual**: Actualizaciones completas de sistema y dependencias

## Implementación

### 1. GitHub Actions Workflows

#### Actualizaciones Semanales de Seguridad
**Archivo**: `.github/workflows/docker-rebuild-security.yml`
- **Frecuencia**: Todos los domingos a las 2:00 AM UTC
- **Propósito**: Aplicar parches de seguridad urgentes
- **Características**:
  - Rebuild completo sin caché (`no-cache: true`)
  - Tags: `8.3`, `8.3-YYYYMMDD`, `latest`
  - Multi-arquitectura (amd64, arm64)

#### Actualizaciones Mensuales Completas
**Archivo**: `.github/workflows/docker-rebuild-monthly.yml`
- **Frecuencia**: Primer día de cada mes a las 3:00 AM UTC
- **Propósito**: Actualización completa de sistema y dependencias
- **Características**:
  - Rebuild completo sin caché (`no-cache: true`)
  - Pull de imágenes base más recientes (`pull: true`)
  - Tags: `8.3`, `8.3-YYYYMM`, `8.3-YYYYMMDD`, `latest`
  - Resumen detallado de cambios

### 2. Mejoras en Scripts de Instalación

#### `php/scripts/packages.sh`
```bash
apt-get update
apt-get upgrade -y        # ✅ NUEVO: Actualiza todos los paquetes
apt-get install -yq ...
apt-get upgrade -y        # ✅ NUEVO: Segundo upgrade post-instalación
apt-get autoremove -y     # ✅ NUEVO: Elimina paquetes obsoletos
apt-get clean             # ✅ NUEVO: Limpia caché
rm -rf /var/lib/apt/lists/*
```

#### `php/scripts/extensions.sh`
```bash
apt-get update
apt-get upgrade -y        # ✅ NUEVO: Actualiza dependencias
apt-get install -yq $buildDeps
apt-get install -yq $runtimeDeps
apt-get autoremove -y     # ✅ NUEVO: Limpia paquetes innecesarios
apt-get clean             # ✅ NUEVO: Reduce tamaño de imagen
rm -rf /var/lib/apt/lists/*
```

## Estrategia de Versionado

### Tags Principales (Rolling)
```yaml
# Siempre apuntan a la última versión con parches de seguridad
abkrim/laravel-gitlab-ci:8.3
abkrim/laravel-gitlab-ci:8.3-alpine
abkrim/laravel-gitlab-ci:8.3-fpm
abkrim/laravel-gitlab-ci:8.3-chromium
abkrim/laravel-gitlab-ci:latest
```

### Tags con Timestamp (Inmutables)
```yaml
# Build diario (actualizaciones semanales)
abkrim/laravel-gitlab-ci:8.3-20250130

# Build mensual (actualizaciones completas)
abkrim/laravel-gitlab-ci:8.3-202501
```

## Recomendaciones de Uso

### Para Desarrollo Local
```yaml
# Usa tags principales para obtener las últimas actualizaciones
image: abkrim/laravel-gitlab-ci:8.3
```
**Ventajas**:
- Siempre actualizado con parches de seguridad
- Sin gestión manual de versiones

**Desventajas**:
- Puede cambiar entre ejecuciones
- Requiere `docker pull` regular

### Para CI/CD en Desarrollo
```yaml
# Usa tags principales con pull automático
image: abkrim/laravel-gitlab-ci:8.3

variables:
  DOCKER_PULL_POLICY: always
```
**Ventajas**:
- Actualizaciones automáticas
- Ideal para detectar problemas temprano

### Para CI/CD en Producción
```yaml
# Usa tags mensuales para estabilidad
image: abkrim/laravel-gitlab-ci:8.3-202501
```
**Ventajas**:
- Reproducibilidad garantizada
- Cambios controlados mensualmente
- Balance entre seguridad y estabilidad

### Para CI/CD Crítico
```yaml
# Usa tags diarios para máximo control
image: abkrim/laravel-gitlab-ci:8.3-20250130
```
**Ventajas**:
- Máxima reproducibilidad
- Control total sobre actualizaciones
- Ideal para entornos regulados

**Desventajas**:
- Requiere actualización manual
- Puede acumular vulnerabilidades si no se actualiza

## Calendario de Actualizaciones

```
Enero 2025
D  L  M  M  J  V  S
         1  2  3  4
 5  6  7  8  9 10 11  <- Domingo 5: Rebuild semanal
12 13 14 15 16 17 18  <- Domingo 12: Rebuild semanal
19 20 21 22 23 24 25  <- Domingo 19: Rebuild semanal
26 27 28 29 30 31     <- Domingo 26: Rebuild semanal

Febrero 2025
D  L  M  M  J  V  S
                   1  <- Sábado 1: Rebuild MENSUAL
 2  3  4  5  6  7  8  <- Domingo 2: Rebuild semanal
 9 10 11 12 13 14 15  <- Domingo 9: Rebuild semanal
...
```

## Ejecución Manual

Si necesitas reconstruir las imágenes fuera del calendario:

1. Ve a [GitHub Actions](https://github.com/abkrim/gitlab-ci-laravel/actions)
2. Selecciona el workflow:
   - `Weekly Security Update Rebuild` (seguridad)
   - `Monthly Full Update Rebuild` (completo)
3. Clic en **Run workflow**
4. Selecciona la rama `master`
5. Confirma la ejecución

## Monitorización

### Verificar Última Actualización
```bash
# Ver la fecha de build de la imagen
docker inspect abkrim/laravel-gitlab-ci:8.3 | grep Created

# Ver todos los tags disponibles en Docker Hub
curl -s https://registry.hub.docker.com/v2/repositories/abkrim/laravel-gitlab-ci/tags | jq -r '.results[].name'
```

### Logs de GitHub Actions
1. [Weekly Security Rebuilds](https://github.com/abkrim/gitlab-ci-laravel/actions/workflows/docker-rebuild-security.yml)
2. [Monthly Full Rebuilds](https://github.com/abkrim/gitlab-ci-laravel/actions/workflows/docker-rebuild-monthly.yml)

### Notificaciones (Opcional)
Considera configurar notificaciones para:
- Fallos en workflows de seguridad
- Completitud de rebuilds mensuales

## Seguridad Adicional

### CVE Scanning
Considera integrar herramientas de escaneo de vulnerabilidades:

```yaml
# Ejemplo con Trivy
- name: Run Trivy vulnerability scanner
  uses: aquasecurity/trivy-action@master
  with:
    image-ref: 'abkrim/laravel-gitlab-ci:8.3'
    format: 'sarif'
    output: 'trivy-results.sarif'
```

### Dependabot (GitHub)
Habilita Dependabot para recibir alertas de seguridad en GitHub Actions:

```yaml
# .github/dependabot.yml
version: 2
updates:
  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
```

## Preguntas Frecuentes

### ¿Por qué semanal Y mensual?
- **Semanal**: Parches de seguridad críticos (CVEs urgentes)
- **Mensual**: Actualizaciones completas incluyendo imágenes base

### ¿Puedo cambiar la frecuencia?
Sí, edita el cron en los archivos de workflow:
```yaml
schedule:
  # Ejemplo: Cada miércoles a las 3 AM
  - cron: '0 3 * * 3'
```

### ¿Cómo rollback si hay un problema?
```yaml
# Usa un tag anterior con timestamp
image: abkrim/laravel-gitlab-ci:8.3-20250123
```

### ¿Qué pasa si falla un rebuild?
- GitHub Actions enviará una notificación por email
- Los tags existentes no se modifican
- Investiga los logs y ejecuta manualmente si es necesario

### ¿Cuánto espacio ocupan todas estas imágenes?
Docker Hub retiene las imágenes indefinidamente. Considera:
- Mantener solo los últimos 12 meses de tags mensuales
- Limpiar tags diarios mayores a 3 meses
- Implementar política de retención en Docker Hub

## Próximos Pasos

- [ ] Configurar notificaciones por email/Slack para fallos
- [ ] Integrar escaneo de vulnerabilidades (Trivy/Snyk)
- [ ] Implementar política de retención de tags antiguos
- [ ] Documentar proceso de rollback detallado
- [ ] Añadir badges de estado en README principal

## Referencias

- [Docker Best Practices](https://docs.docker.com/develop/dev-best-practices/)
- [GitHub Actions Scheduled Events](https://docs.github.com/en/actions/using-workflows/events-that-trigger-workflows#schedule)
- [Debian Security Advisories](https://www.debian.org/security/)
- [PHP Security Updates](https://www.php.net/security/)

---

**Última actualización**: 2025-01-30
**Autor**: @abkrim
**Estado**: ✅ Implementado y activo
