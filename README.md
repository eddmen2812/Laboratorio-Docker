# 📘 Manual de Instalación - Laboratorio Docker Multi-Servicio

## 📋 Tabla de Contenidos

- [Introducción](#-introducción)
- [Prerequisitos](#-prerequisitos)
- [Arquitectura del Sistema](#-arquitectura-del-sistema)
- [Preparación del Entorno](#-preparación-del-entorno)
- [Instalación Paso a Paso](#-instalación-paso-a-paso)
- [Configuración Post-Instalación](#-configuración-post-instalación)
- [Acceso a los Servicios](#-acceso-a-los-servicios)

---

## 🎯 Introducción

Este laboratorio Docker implementa un ecosistema completo de aplicaciones empresariales de código abierto para gestión empresarial, proyectos y servicios TI. Todo el stack se ejecuta de forma local utilizando contenedores Docker, permitiendo un ambiente de desarrollo, pruebas o producción aislado y fácilmente reproducible.

### 🏗️ Componentes del Laboratorio

- 🔵 **Odoo ERP v17**: Sistema de gestión empresarial completo (CRM, ventas, inventario, contabilidad)
- 🟢 **OpenProject v14**: Herramienta de gestión de proyectos y colaboración
- 🔴 **iTop ITSM**: Sistema de gestión de servicios de TI (ITIL compliant)
- 🗄️ **PostgreSQL 14.1**: Base de datos relacional para Odoo y OpenProject
- 🗄️ **MariaDB 10.11**: Base de datos para iTop
- 🛠️ **pgAdmin 4**: Interface web para administración de PostgreSQL
- 📊 **pgBadger**: Análisis de rendimiento de PostgreSQL
- 📖 **SchemaSpy**: Documentación automática de esquemas de base de datos
- 🌐 **Nginx**: Proxy reverso para enrutamiento de aplicaciones
- 💾 **Memcached**: Sistema de caché para OpenProject

### 🎁 Ventajas de este Stack

- ✅ 100% Software Libre: Todas las aplicaciones son open source
- ✅ Ambiente Aislado: Contenedores Docker independientes
- ✅ Fácil Reproducción: Configuración versionada y automatizada
- ✅ Multiservicio: Múltiples aplicaciones integradas
- ✅ Producción Ready: Configuraciones optimizadas para rendimiento
- ✅ Monitoreo Incluido: Herramientas de análisis y documentación

---

## ✅ Prerequisitos

### 📌 Software Requerido

Antes de comenzar, debes tener instalado en tu sistema:

| Software | Versión Mínima | Versión Recomendada | Propósito |
|----------|----------------|---------------------|-----------|
| Docker | 20.10+ | 25.5.1 | Motor de contenedores |
| Docker Compose | 2.0+ | v2.40.0 | Orquestación de contenedores |
| Git | 2.0+ | Latest | Control de versiones (opcional) |

#### 🔍 Verificar Instalación de Docker

```bash
# Verificar versión de Docker
docker --version
# Salida esperada: Docker version 25.5.1, build xyz

# Verificar versión de Docker Compose
docker compose version
# Salida esperada: Docker Compose version v2.40.0

# Verificar que Docker esté corriendo
docker ps
# Si funciona, Docker está activo
```

### 💻 Requisitos de Hardware

| Recurso | Mínimo | Recomendado | Notas |
|---------|--------|-------------|-------|
| CPU | 4 cores | 8+ cores | Para mejor rendimiento |
| RAM | 8 GB | 16+ GB | Múltiples servicios requieren memoria |
| Disco | 20 GB libre | 50+ GB | Bases de datos y logs |
| Red | Conexión estable | - | Para descargar imágenes Docker |

### 🔌 Puertos Requeridos

⚠️ **CRÍTICO**: Antes de iniciar, verifica que estos puertos estén LIBRES en tu sistema:

| Puerto | Servicio | Protocolo |
|--------|----------|-----------|
| 80 | Nginx Dashboard | HTTP |
| 443 | Nginx SSL (futuro) | HTTPS |
| 5432 | PostgreSQL | TCP |
| 3306 | MariaDB | TCP |
| 8069 | Odoo Web | HTTP |
| 8072 | Odoo Longpolling | WebSocket |
| 8080 | OpenProject | HTTP |
| 8081 | iTop | HTTP |
| 5050 | pgAdmin | HTTP |
| 11211 | Memcached | TCP |

#### 🔍 Verificar Puertos Disponibles

**En Linux/macOS:**
```bash
# Verificar todos los puertos críticos
for port in 80 443 5432 3306 8069 8072 8080 8081 5050; do
    echo "Verificando puerto $port..."
    sudo lsof -i :$port || echo "  ✅ Puerto $port disponible"
done
```

**En Windows (PowerShell):**
```powershell
# Verificar puertos en uso
netstat -ano | findstr "80 443 5432 3306 8069 8072 8080 8081 5050"
# Si no hay salida, los puertos están libres
```


### 🔐 Permisos de Usuario

Este laboratorio requiere permisos de superusuario (root) en ciertos momentos:

```bash
# Verificar que puedes usar sudo
sudo -v

# Agregar tu usuario al grupo docker (si no lo está)
sudo usermod -aG docker $USER

# Aplicar cambios (reloguear o ejecutar)
newgrp docker

# Verificar que puedes ejecutar docker sin sudo
docker ps
```

---

## 🏗️ Arquitectura del Sistema

### 📐 Diagrama de Componentes

```
┌─────────────────────────────────────────────────────────────┐
│                     NGINX REVERSE PROXY                     │
│                      (Puerto 80/443)                        │
└───────────┬─────────────────────────────────┬───────────────┘
            │                                 │
    ┌───────┴────────┐              ┌────────┴────────┐
    │   APLICACIONES  │              │   HERRAMIENTAS   │
    │   EMPRESARIALES │              │  ADMINISTRACIÓN  │
    └───────┬────────┘              └────────┬────────┘
            │                                 │
    ┌───────┼─────────┬──────────┐   ┌───────┼──────────┬────────┐
    │       │         │          │   │       │          │        │
┌───▼───┐┌──▼──┐┌────▼────┐ ┌───▼───┐┌────▼────┐ ┌────▼──┐ ┌──▼──┐
│ Odoo  ││Open ││  iTop   │ │pgAdmin││pgBadger │ │Schema │ │Nginx│
│  ERP  ││Proj.││  ITSM   │ │  Web  ││ Reports │ │ Spy   │ │ Web │
└───┬───┘└──┬──┘└────┬────┘ └───────┘└─────────┘ └───────┘ └─────┘
    │       │        │
    └───────┼────────┘
            │
    ┌───────┴────────┐
    │   BASES DE     │
    │     DATOS      │
    └───────┬────────┘
            │
    ┌───────┼──────────┐
    │       │          │
┌───▼────┐ ┌▼────────┐
│Postgre │ │ MariaDB │
│  SQL   │ │         │
└────────┘ └─────────┘
```

### 🔄 Flujo de Datos

1. **Usuario** → Accede a `http://localhost` (Dashboard)
2. **Nginx** → Enruta peticiones según la URL:
   - `/web` → Odoo
   - `/openproject` → OpenProject
   - `/itop` → iTop
   - `/pgadmin4` → pgAdmin
3. **Aplicaciones** → Se conectan a sus respectivas bases de datos
4. **Herramientas de Análisis** → Generan reportes periódicos

---

## 🚀 Preparación del Entorno

### 📁 Paso 1: Crear Directorio del Proyecto

```bash
# Crear directorio en /opt (recomendado para producción)
sudo mkdir -p /opt/lab-docker2

# Cambiar propietario al usuario actual
sudo chown -R $USER:$USER /opt/lab-docker2

# Navegar al directorio
cd /opt/lab-docker2

# Verificar ubicación
pwd
# Salida: /opt/lab-docker2
```

### 📄 Paso 2: Crear Archivos de Configuración o Descargarlos de: **[¡Github/eddmen2812!](https://github.com/eddmen2812/Laboratorio-Docker)**

Necesitas crear los siguientes archivos base en el directorio `/opt/lab-docker2`:

#### 1️⃣ Archivo .env

Este archivo contiene todas las variables de entorno y credenciales.

```bash
# Crear archivo .env
nano .env
```

Copiar o descargar el contenido del archivo .env

**Aspectos importantes del .env:**

- 🔑 Contiene todas las credenciales de acceso
- 🌍 Define puertos de cada servicio
- 🗄️ Configura bases de datos
- 🔐 Genera claves secretas para OpenProject
- ⏰ Establece zona horaria (America/Guayaquil)

```bash
# Verificar que el archivo se creó
ls -lh .env
```

#### 2️⃣ Archivo docker-compose.yml

Este archivo define todos los servicios y su orquestación.

```bash
# Crear archivo docker-compose.yml
nano docker-compose.yml
```

Copiar o descargar el contenido del archivo docker-compose.yml

**Componentes del docker-compose.yml:**

| Sección | Propósito |
|---------|-----------|
| `services:` | Define cada contenedor (db, odoo, openproject, etc.) |
| `volumes:` | Almacenamiento persistente de datos |
| `networks:` | Red interna para comunicación entre contenedores |
| `healthcheck:` | Verificaciones de salud de servicios |
| `depends_on:` | Orden de inicio de contenedores |

#### 3️⃣ Dockerfile para SchemaSpy

Este Dockerfile personaliza la imagen de SchemaSpy para agregar el cliente de PostgreSQL.

```bash
# Crear Dockerfile
nano Dockerfile
```

Copiar o descargar el contenido del Dockerfile 

**¿Qué hace este Dockerfile?**

- 📦 Parte de la imagen oficial de SchemaSpy
- 🔧 Instala postgresql-client para conectarse a PostgreSQL
- 👤 Ejecuta como usuario no privilegiado (seguridad)

#### 4️⃣ Script de Setup

Este script automatiza la creación de toda la estructura de directorios y archivos de configuración.

```bash
# Crear script de setup
nano setup-environment.sh
```

Copiar o descargar el contenido del script setup-environment.sh 

**¿Qué hace este script?**
- ✅ Crea estructura completa de directorios
- ✅ Genera archivos de configuración (PostgreSQL, MariaDB, Nginx, Odoo)
- ✅ Configura permisos necesarios
- ✅ Crea scripts auxiliares (pgBadger, SchemaSpy)
- ✅ Genera dashboard HTML
- ✅ Prepara módulos personalizados de Odoo

```bash
# Dar permisos de ejecución al script
chmod +x setup-environment.sh

# Verificar permisos
ls -lh setup-environment.sh
# Debe mostrar: -rwxr-xr-x
```


---

## 🔨 Instalación Paso a Paso

### 📍 Paso 1: Ejecutar Script de Setup

Este es el primer paso crítico que prepara todo el entorno.

```bash
# Asegurarse de estar en el directorio correcto
cd /opt/lab-docker2

# Ejecutar el script de setup
./setup-environment.sh
```

**⏱️ Tiempo estimado: 30 segundos - 1 minuto**

**Salida esperada:**
```
=========================================
Setting up Odoo Docker Environment
=========================================
Creating directory structure...
Creating init-databases configuration...
Creating mariadb.cnf...
Creating PostgreSQL configuration...
Creating pg_hba.conf...
Creating Odoo configuration...
Creating Nginx configuration...
Creating pgAdmin servers configuration...
Creating SchemaSpy configuration...
Creating pgBadger runner script...
Creating SchemaSpy runner script...
Creating sample Odoo module...
Creating dashboard HTML...
Dashboard HTML creado en nginx_html/index.html
Setting permissions...
=========================================
Environment setup completed!
=========================================
```


#### 🔍 Verificar Estructura Creada

```bash
# Listar estructura de directorios creada
tree -L 2 /opt/lab-docker2
# o
find /opt/lab-docker2 -type d -maxdepth 2
```

**Estructura esperada:**
```
/opt/lab-docker2/
├── scripts/
│   ├── init-databases.sql
│   ├── run_pgbadger.sh
│   └── run_schemaspy.sh
├── config/
│   ├── postgresql.conf
│   ├── pg_hba.conf
│   ├── odoo.conf
│   ├── nginx.conf
│   ├── nginx-conf.d/
│   ├── mariadb.cnf
│   ├── servers.json
│   └── schemaspy.properties
├── logs/
│   ├── odoo/
│   ├── postgresql/
│   ├── nginx/
│   ├── openproject/
│   ├── itop/
│   └── mariadb/
├── output/
│   ├── pgbadger/
│   └── schemaspy/
├── backups/
│   ├── openproject/
│   └── itop/
├── nginx_html/
│   └── index.html
├── extra-addons/
│   └── custom_module/
├── .env
├── docker-compose.yml
├── Dockerfile
└── setup-environment.sh
```

### 🐳 Paso 2: Construir Imagen Personalizada de SchemaSpy

Antes de levantar los servicios, debemos construir la imagen personalizada de SchemaSpy.

```bash
# Construir la imagen desde el Dockerfile
docker build -t my_schemaspy_custom:latest .
```

**⏱️ Tiempo estimado: 2-5 minutos** (depende de tu conexión a internet)

**Salida esperada:**
```
[+] Building 45.2s (8/8) FINISHED
 => [internal] load build definition from Dockerfile
 => => transferring dockerfile: 173B
 => [internal] load .dockerignore
 => [internal] load metadata for docker.io/schemaspy/schemaspy:latest
 => [1/3] FROM docker.io/schemaspy/schemaspy:latest
 => [2/3] RUN apt-get update && apt-get install -y postgresql-client
 => [3/3] USER 1000
 => exporting to image
 => => exporting layers
 => => writing image sha256:abc123...
 => => naming to docker.io/library/my_schemaspy_custom:latest
```

#### 🔍 Verificar Imagen Creada

```bash
# Listar imágenes Docker
docker images | grep schemaspy

# Salida esperada:
# my_schemaspy_custom    latest    abc123def456    2 minutes ago    XXX MB
```

### 🚀 Paso 3: Levantar Todos los Servicios

Ahora iniciamos todos los contenedores con Docker Compose.

```bash
# Levantar servicios en modo detached (segundo plano)
docker compose up -d --build
```

**⏱️ Tiempo estimado: 5-10 minutos** (primera vez, descarga imágenes)

**Fases del proceso:**

1. **📥 Descarga de Imágenes** (2-5 min)
   - PostgreSQL 14.1
   - MariaDB 10.11
   - Odoo 17
   - OpenProject 14
   - iTop
   - pgAdmin 4
   - Nginx
   - Memcached

2. **🏗️ Creación de Contenedores** (1-2 min)
   - Crea red `odoo-network`
   - Crea volúmenes persistentes
   - Inicia contenedores en orden

3. **⚙️ Inicialización de Servicios** (2-3 min)
   - Bases de datos se inicializan
   - Aplicaciones configuran entorno
   - Health checks verifican estado

**Salida esperada:**
```
[+] Running 15/15
 ✔ Network odoo-network                 Created
 ✔ Volume "postgres_data"               Created
 ✔ Volume "mariadb_data"                Created
 ✔ Volume "odoo_data"                   Created
 ✔ Volume "openproject_data"            Created
 ✔ Volume "itop_data"                   Created
 ✔ Volume "pgadmin_data"                Created
 ✔ Container odoo_postgres              Started
 ✔ Container itop_mariadb               Started
 ✔ Container openproject_cache          Started
 ✔ Container odoo_app                   Started
 ✔ Container openproject_app            Started
 ✔ Container itop_app                   Started
 ✔ Container odoo_pgadmin               Started
 ✔ Container odoo_nginx                 Started
```


### ⏳ Paso 4: Esperar Inicialización Completa

⚠️ **IMPORTANTE**: Los servicios tardan en inicializarse completamente.

```bash
# Monitorear el estado de los contenedores
watch -n 2 'docker compose ps'

# O verificar una sola vez
docker compose ps
```

**Estados esperados:**

| Contenedor | Estado Inicial | Estado Final | Tiempo |
|------------|----------------|--------------|---------|
| odoo_postgres | starting | healthy | 30s - 1min |
| itop_mariadb | starting | healthy | 30s - 1min |
| openproject_cache | starting | running | 10s |
| odoo_app | starting | running | 2-3 min |
| openproject_app | starting | healthy | 5-10 min |
| itop_app | starting | healthy | 2-3 min |
| odoo_pgadmin | starting | running | 30s |
| odoo_nginx | starting | running | 10s |

![](/img/image.png)

#### 📊 Verificar Logs en Tiempo Real

```bash
# Ver logs de todos los servicios
docker compose logs -f

# Ver logs de un servicio específico
docker compose logs -f openproject

# Ver últimas 50 líneas de logs
docker compose logs --tail=50 odoo
```

**Indicadores de inicialización exitosa:**

**PostgreSQL:**
```
odoo_postgres | LOG:  database system is ready to accept connections
```

**Odoo:**
```
odoo_app | INFO odoo_db odoo.modules.registry: Registry loaded in X.XXX
odoo_app | HTTP service (werkzeug) running on 0.0.0.0:8069
```

**OpenProject:**
```
openproject_app | [ok] The database has been migrated successfully.
openproject_app | [ok] OpenProject is starting...
```

**iTop:**
```
itop_app | Apache server started
```

---

## ⚙️ Configuración Post-Instalación

### 🔴 Configuración Especial de iTop (CRÍTICO)

iTop requiere una configuración manual especial antes de su primer uso. Este es un paso obligatorio.

#### 📝 Paso 1: Acceder al Contenedor de iTop

```bash
# Listar contenedores para confirmar el nombre
docker ps | grep itop

# Acceder a la terminal del contenedor de iTop
docker exec -it itop_app bash
```

**Salida esperada:**
```
root@abc123:/var/www/html#
```


#### 🔓 Paso 2: Modificar Permisos de Instalación

```bash
# Dentro del contenedor, ejecutar:
chmod -R 777 /var/www/html/env-production

# Verificar permisos
ls -la /var/www/html/ | grep env-production
```

**Salida esperada:**
```
drwxrwxrwx  2 www-data www-data  4096 Nov 28 12:00 env-production
```

**¿Por qué este paso?**
- 🔧 iTop necesita escribir archivos de configuración durante la instalación
- 🗃️ El directorio `env-production` almacena la configuración de la instancia
- ✍️ Permisos 777 permiten escritura temporal para el wizard de instalación

```bash
# Salir del contenedor
exit
```

#### 🌐 Paso 3: Ejecutar Wizard de Instalación Web

Ahora accede a iTop desde tu navegador:
```
http://localhost:8081
```

**Wizard de Instalación iTop:**

1. **🌍 Idioma**: Selecciona "Español" o tu preferencia

2. **📋 Licencia**: Acepta términos de la licencia AGPL

3. **🗄️ Configuración de Base de Datos**:
   ```
   Servidor:          mariadb
   Puerto:            3306
   Base de Datos:     itop_db
   Usuario:           itop
   Contraseña:        itop_password_2024
   ```

4. **👤 Cuenta de Administrador**:
   ```
   Usuario:           admin
   Contraseña:        itop_admin_2024
   Email:             admin@itop.local
   Idioma:            Español
   ```

5. **📦 Módulos y Configuración**:
   - Selecciona "Instalación Completa" (recomendado)
   - O personaliza módulos según necesidades:
     - ✅ Gestión de Tickets
     - ✅ Gestión de Cambios
     - ✅ Gestión de Problemas
     - ✅ CMDB (Base de Datos de Configuración)
     - ✅ Gestión de Usuarios e Incidencias

6. **⚙️ Opciones Adicionales**:
   - Zona horaria: America/Guayaquil
   - Formato de fecha: según preferencia
   - Notificaciones por email: Configurar luego (opcional)

7. **🚀 Finalizar Instalación**:
   - Espera a que complete (1-2 minutos)
   - Verás mensaje: "✅ iTop ha sido instalado correctamente"

![](/img/img1.jpeg)

#### 🔒 Paso 4: Restaurar Permisos de Seguridad

⚠️ **MUY IMPORTANTE**: Después de completar la instalación, debes restaurar permisos seguros.

```bash
# Acceder nuevamente al contenedor
docker exec -it itop_app bash

# Restaurar permisos seguros
chmod -R 755 /var/www/html/env-production

# Verificar
ls -la /var/www/html/ | grep env-production
```

**Salida esperada:**
```
drwxr-xr-x  2 www-data www-data  4096 Nov 28 12:15 env-production
```

```bash
# Salir del contenedor
exit
```

**¿Por qué restaurar permisos?**
- 🔐 Seguridad: previene modificaciones no autorizadas
- 🛡️ Mejores prácticas de hardening
- 🚨 Evita que usuarios web modifiquen configuración

#### ✅ Paso 5: Verificar Instalación de iTop

```bash
# Reiniciar contenedor de iTop (opcional, recomendado)
docker compose restart itop

# Ver logs para confirmar
docker compose logs -f itop
```

Accede nuevamente a:
```
http://localhost:8081
```


### 🔄 Verificación Final de Todos los Servicios

```bash
# Estado de todos los contenedores
docker compose ps

# Uso de recursos
docker stats --no-stream

# Verificar conectividad de red
docker network inspect odoo-network
```

![](/img/image.png)

---

## 🌐 Acceso a los Servicios

### 📊 Dashboard Principal

**URL**: `http://localhost`

El dashboard es un panel HTML personalizado que centraliza el acceso a todos los servicios.

**Características:**
- 🎨 Interfaz moderna y responsive
- 🔗 Links directos a todas las aplicaciones
- 📡 Indicadores de estado en tiempo real
- 📋 Comandos útiles de Docker
- 🔓 Sección de credenciales protegida

![](/img/image2.png)

### 🔵 Odoo ERP

| Parámetro | Valor |
|-----------|-------|
| **URL Principal** | `http://localhost/web` |
| **URL Directa** | `http://localhost:8069` |
| **Usuario** | `admin@example.com` |
| **Contraseña** | `admin_password_2024` |
| **Base de Datos** | `odoo_db` |

**Primera vez en Odoo:**
1. Accede a `http://localhost:8069`
2. Selecciona base de datos: `odoo_db`
3. Ingresa credenciales de admin
4. Explora módulos disponibles

**Módulos principales:**
- 📞 CRM
- 💰 Contabilidad
- 📦 Inventario
- 🛒 Ventas
- 👥 Recursos Humanos
- 🏭 Manufactura
- 📊 Reportes

![](/img/odo.png)

### 🟢 OpenProject

| Parámetro | Valor |
|-----------|-------|
| **URL Proxy** | `http://localhost/openproject` |
| **URL Directa** | `http://localhost:8080` |
| **Usuario** | `admin` |
| **Email** | `admin@openproject.local` |
| **Contraseña** | `openproject_admin_2024` |
| **Base de Datos** | `openproject_db` |

**⏱️ Nota**: OpenProject puede tardar hasta **10 minutos** en cargar completamente la primera vez.

**Funcionalidades:**
- 📋 Gestión de Proyectos
- 📅 Diagramas de Gantt
- 🔄 Tableros Kanban
- ⏰ Seguimiento de tiempo
- 📊 Reportes y métricas
- 📎 Gestión de documentos
- 👥 Colaboración en equipo

![](/img/openpro.jpeg)

### 🔴 iTop ITSM

| Parámetro | Valor |
|-----------|-------|
| **URL Proxy** | `http://localhost/itop` |
| **URL Directa** | `http://localhost:8081` |
| **Usuario** | `admin` |
| **Contraseña** | `itop_admin_2024` |
| **Email** | `admin@itop.local` |
| **Base de Datos** | `itop_db` |

**Funcionalidades ITIL:**
- 🎫 Gestión de Tickets/Incidencias
- 🔄 Gestión de Cambios
- 🔍 Gestión de Problemas
- 📋 Base de Datos de Configuración (CMDB)
- 📞 Service Desk
- 📊 SLA Management
- 📈 Reportes y KPIs

![](/img/img1.jpeg)

### 🛠️ pgAdmin 4

| Parámetro | Valor |
|-----------|-------|
| **URL** | `http://localhost:5050` |
| **Email** | `admin@pgadmin.com` |
| **Contraseña** | `pgadmin_password_2024` |

**Servidores preconfigurados:**

**Servidor 1: Odoo PostgreSQL**
```
Host:     db
Puerto:   5432
Usuario:  odoo
Password: odoo_password_2024
DB:       odoo_db, postgres
```

**Servidor 2: OpenProject PostgreSQL**
```
Host:     db
Puerto:   5432
Usuario:  openproject
Password: openproject_password_2024
DB:       openproject_db
```

**Funcionalidades:**
- 🗄️ Explorador de bases de datos
- 📝 Editor de queries SQL
- 📊 Visualización de datos
- 🔧 Administración de usuarios
- 💾 Backup y restore
- 📈 Monitor de rendimiento

![](/img/pgadmin.png)

### 📊 pgBadger (Análisis de Performance)

| Parámetro | Valor |
|-----------|-------|
| **URL** | `http://localhost/pgbadger` |
| **Actualización** | Cada 1 hora |
| **Logs analizados** | PostgreSQL |

**Reportes generados:**
- 📈 Queries más lentos
- 🔥 Queries más frecuentes
- 💾 Uso de memoria
- 🔒 Locks y bloqueos
- ⏱️ Tiempos de conexión
- 📊 Estadísticas de sesiones


### 📖 SchemaSpy (Documentación de BD)

| Parámetro | Valor |
|-----------|-------|
| **URL** | `http://localhost/schemaspy` |
| **Actualización** | Cada 6 horas |
| **Base de datos** | odoo_db |

**Documentación generada:**
- 🗺️ Diagrama ER (Entity-Relationship)
- 📋 Tablas y columnas
- 🔗 Relaciones y FK
- 📊 Índices y constraints
- 📈 Estadísticas de tablas
- 🔍 Búsqueda de elementos

![](/img/schemaspy.png)

## ✅ Checklist de Instalación

Use este checklist para verificar que todo esté funcionando:

- [ ] Docker y Docker Compose instalados y verificados
- [ ] Puertos requeridos libres y disponibles
- [ ] Directorio `/opt/lab-docker2` creado
- [ ] Archivos `.env`, `docker-compose.yml`, `Dockerfile` creados
- [ ] Script `setup-environment.sh` ejecutado exitosamente
- [ ] Imagen `my_schemaspy_custom:latest` construida
- [ ] Servicios levantados con `docker compose up -d --build`
- [ ] Esperado 10 minutos para inicialización completa
- [ ] Configuración especial de iTop completada (chmod 777 → instalación → chmod 755)
- [ ] Dashboard accesible en `http://localhost`
- [ ] Odoo accesible y login funciona
- [ ] OpenProject accesible y login funciona
- [ ] iTop accesible y login funciona
- [ ] pgAdmin accesible y servidores configurados
- [ ] pgBadger generando reportes
- [ ] SchemaSpy generando documentación
- [ ] Todos los contenedores en estado `healthy` o `running`

---

## 🎉 ¡Instalación Completada!

Si has llegado hasta aquí y todos los servicios están funcionando, **¡felicitaciones!** 🎊

Ahora tienes un laboratorio empresarial completo con:

✅ **ERP (Odoo)** para gestión empresarial  
✅ **Project Management (OpenProject)** para gestión de proyectos  
✅ **ITSM (iTop)** para gestión de servicios TI  
✅ **Herramientas de administración** y monitoreo