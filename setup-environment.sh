#!/bin/bash

# Setup Environment Script for Odoo Docker Lab
# Run this script as root from /opt/lab-docker2

set -e

echo "========================================="
echo "Setting up Odoo Docker Environment"
echo "========================================="

# Create directory structure if not exists
echo "Creating directory structure..."
mkdir -p scripts config/nginx-conf.d logs/odoo logs/postgresql logs/nginx logs/openproject logs/itop logs/mariadb
mkdir -p output/pgbadger output/schemaspy
mkdir -p nginx_html
mkdir -p backups/openproject backups/itop
mkdir -p extra-addons/custom_module

# Set proper permissions for logs directories
chmod -R 777 logs/
chmod -R 777 output/
chmod -R 777 backups/


# Generar secret key si no existe en .env
if ! grep -q "OPENPROJECT_SECRET_KEY=" .env; then
    echo "Generando secret key para OpenProject..."
    SECRET_KEY=$(openssl rand -hex 32)
    sed -i "3d6ed8535759ec4fc36186b198b43e6bbc5cce80894c297ab25739b2b42ace9c/$SECRET_KEY/" .env
    echo "Secret key generado y actualizado en .env"
fi

# Create init-databasest configuration
echo "Creating init-databases configuration..."
cat > scripts/init-databases.sql << 'EOF'
-- Script de inicialización para crear múltiples bases de datos
-- Este script se ejecuta automáticamente cuando el contenedor de PostgreSQL se inicia por primera vez

-- Crear usuario para OpenProject si no existe
DO
$do$
BEGIN
   IF NOT EXISTS (
      SELECT FROM pg_catalog.pg_user
      WHERE  usename = 'openproject') THEN

      CREATE USER openproject WITH PASSWORD 'openproject_password_2024';
   END IF;
END
$do$;

-- Crear base de datos para OpenProject si no existe
SELECT 'CREATE DATABASE openproject_db OWNER openproject'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'openproject_db')\gexec

-- Otorgar todos los privilegios al usuario openproject en su base de datos
GRANT ALL PRIVILEGES ON DATABASE openproject_db TO openproject;

-- Asegurar que el usuario odoo tenga permisos en su base de datos
GRANT ALL PRIVILEGES ON DATABASE postgres TO odoo;

-- Crear la base de datos de Odoo si no existe
SELECT 'CREATE DATABASE odoo_db OWNER odoo'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'odoo_db')\gexec

-- Otorgar todos los privilegios al usuario odoo en su base de datos
GRANT ALL PRIVILEGES ON DATABASE odoo_db TO odoo;

-- Configurar permisos para pg_stat_statements si está disponible
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

-- Mensaje de confirmación
DO $$
BEGIN
  RAISE NOTICE 'Bases de datos inicializadas correctamente:';
  RAISE NOTICE '- odoo_db para Odoo ERP';
  RAISE NOTICE '- openproject_db para OpenProject';
END $$;
EOF

# Create mariadb.cnf
echo "Creating mariadb.cnf..."
cat > config/mariadb.cnf << 'EOF'
[mysqld]
# Character Set Configuration
character-set-server = utf8mb4
collation-server = utf8mb4_unicode_ci

# Performance Settings
max_allowed_packet = 256M
innodb_buffer_pool_size = 512M
innodb_log_file_size = 128M
innodb_flush_log_at_trx_commit = 2
innodb_flush_method = O_DIRECT

# Connection Settings
max_connections = 200
connect_timeout = 10
wait_timeout = 600
interactive_timeout = 600

# Query Cache (disabled in newer versions)
query_cache_type = 0
query_cache_size = 0

# Logging
general_log = 0
slow_query_log = 1
slow_query_log_file = /var/log/mysql/slow.log
long_query_time = 2
log_queries_not_using_indexes = 1

# Binary Logging
log_bin = /var/log/mysql/mysql-bin.log
expire_logs_days = 7
max_binlog_size = 100M

# Error Logging
log_error = /var/log/mysql/error.log

# Timezone
default-time-zone = '+00:00'

[client]
default-character-set = utf8mb4

[mysql]
default-character-set = utf8mb4
EOF

# Create PostgreSQL configuration
echo "Creating PostgreSQL configuration..."
cat > config/postgresql.conf << 'EOF'
# PostgreSQL Configuration for Docker
listen_addresses = '*'
max_connections = 200
shared_buffers = 256MB
effective_cache_size = 1GB
maintenance_work_mem = 64MB
checkpoint_completion_target = 0.9
wal_buffers = 16MB
default_statistics_target = 100
random_page_cost = 1.1
effective_io_concurrency = 200
work_mem = 1310kB
min_wal_size = 1GB
max_wal_size = 4GB

# Logging Configuration
log_line_prefix = '%t [%p]: [%l-1] user=%u,db=%d,app=%a,client=%h '
logging_collector = on
log_directory = '/var/lib/postgresql/data/log'
log_filename = 'postgresql-%Y-%m-%d-%a.log'
log_truncate_on_rotation = on
log_rotation_age = 1d
log_rotation_size = 100MB
log_checkpoints = on
log_connections = on
log_disconnections = on
log_duration = off
log_error_verbosity = default
log_lock_waits = on
log_statement = 'all'
log_temp_files = 0
log_autovacuum_min_duration = 0
log_min_duration_statement = 0
log_min_messages = warning
log_min_error_statement = error
log_timezone = 'America/Guayaquil'

# Performance Tuning
shared_preload_libraries = 'pg_stat_statements'
pg_stat_statements.max = 10000
pg_stat_statements.track = all
EOF

# Create pg_hba.conf
echo "Creating pg_hba.conf..."
cat > config/pg_hba.conf << 'EOF'
# PostgreSQL Client Authentication Configuration File
# TYPE  DATABASE        USER            ADDRESS                 METHOD

# "local" is for Unix domain socket connections only
local   all             all                                     trust

# IPv4 local connections:
host    all             all             127.0.0.1/32            trust
host    all             all             0.0.0.0/0               md5

# IPv6 local connections:
host    all             all             ::1/128                 trust
host    all             all             ::0/0                   md5

# Allow replication connections
host    replication     all             0.0.0.0/0               md5
EOF

# Create Odoo configuration
echo "Creating Odoo configuration..."
cat > config/odoo.conf << 'EOF'
[options]
; Database settings
db_host = db
db_port = 5432
db_user = odoo
db_password = odoo_password_2024
db_name = odoo_db
db_template = template0
list_db = True

; Paths
addons_path = /mnt/extra-addons,/usr/lib/python3/dist-packages/odoo/addons
data_dir = /var/lib/odoo

; Logging
logfile = /var/log/odoo/odoo.log
log_level = info
log_handler = :INFO
log_db = False
log_db_level = warning

; Performance
workers = 4
max_cron_threads = 2
limit_memory_hard = 2677721600
limit_memory_soft = 2147483648
limit_request = 8192
limit_time_cpu = 600
limit_time_real = 1200
limit_time_real_cron = -1

; Web settings
xmlrpc = True
xmlrpc_interface = 
xmlrpc_port = 8069
longpolling_port = 8072
proxy_mode = True

; Security
admin_passwd = admin_password_2024
csrf = True
EOF

# Create Nginx configuration
echo "Creating Nginx configuration..."
cat > config/nginx.conf << 'EOF'
user nginx;
worker_processes auto;
error_log /var/log/nginx/error.log warn;
pid /var/run/nginx.pid;

events {
    worker_connections 1024;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;
    
    log_format main '$remote_addr - $remote_user [$time_local] "$request" '
                    '$status $body_bytes_sent "$http_referer" '
                    '"$http_user_agent" "$http_x_forwarded_for"';
    
    access_log /var/log/nginx/access.log main;
    
    sendfile on;
    tcp_nopush on;
    tcp_nodelay on;
    keepalive_timeout 65;
    types_hash_max_size 2048;
    client_max_body_size 100M;
    
    # Gzip Settings
    gzip on;
    gzip_disable "msie6";
    gzip_vary on;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml application/xml+rss text/javascript;

    # Upstream definitions
    upstream odoo {
        server odoo:8069;
    }
    
    upstream odoochat {
        server odoo:8072;
    }
    
    upstream openproject {
        server openproject:8080;
    }
    
    upstream itop {
        server itop:80;
    }
    
    upstream pgadmin {
        server pgadmin:5050;
    }

    # Default server - Dashboard
    server {
        listen 80 default_server;
        server_name _;
        
        # Dashboard principal
        location = / {
            root /usr/share/nginx/html;
            index index.html;
            try_files /index.html =404;
        }
        
        # Archivos estáticos del dashboard
        location /static/ {
            root /usr/share/nginx/html;
            try_files $uri $uri/ =404;
        }
        
        # iTop - IT Service Management
        location /itop {
            rewrite ^/itop/?(.*) /$1 break;
            
            proxy_pass http://itop;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            proxy_set_header X-Forwarded-Host $host;
            
            # iTop specific headers
            proxy_redirect http://itop/ /itop/;
            proxy_redirect http://localhost:8081/ /itop/;
            
            proxy_buffering off;
            proxy_request_buffering off;
            
            # Timeouts for iTop operations
            proxy_connect_timeout 600;
            proxy_send_timeout 600;
            proxy_read_timeout 600;
            send_timeout 600;
        }
        
        # iTop assets and static files
        location ~* ^/itop/(css|js|images|env-production)/ {
            rewrite ^/itop/?(.*) /$1 break;
            proxy_pass http://itop;
            proxy_cache_valid 200 60m;
            expires 1d;
            add_header Cache-Control "public, immutable";
        }
        
        # OpenProject con todas sus rutas
        location /openproject {
            rewrite ^/openproject/?(.*) /$1 break;
            
            proxy_pass http://openproject;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            proxy_set_header X-Forwarded-Host $host;
            
            proxy_redirect http://openproject/ /openproject/;
            proxy_redirect http://localhost:8080/ /openproject/;
            
            proxy_buffering off;
            proxy_request_buffering off;
            
            proxy_connect_timeout 600;
            proxy_send_timeout 600;
            proxy_read_timeout 600;
            send_timeout 600;
            
            # WebSocket support
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";
        }
        
        # Assets de OpenProject
        location ~* ^/openproject/assets/ {
            rewrite ^/openproject/?(.*) /$1 break;
            proxy_pass http://openproject;
            proxy_cache_valid 200 60m;
            expires 1d;
            add_header Cache-Control "public, immutable";
        }
        
        # API de OpenProject
        location ~* ^/openproject/api/ {
            rewrite ^/openproject/?(.*) /$1 break;
            proxy_pass http://openproject;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            proxy_buffering off;
        }
        
        # Odoo - Ruta principal
        location /web {
            proxy_pass http://odoo;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            proxy_set_header X-Forwarded-Host $host;
            proxy_redirect off;
            proxy_buffering off;
        }
        
        # Rutas de Odoo
        location ~ ^/(web/|login|logout) {
            proxy_pass http://odoo;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            proxy_set_header X-Forwarded-Host $host;
            proxy_redirect off;
            proxy_buffering off;
        }
        
        # Odoo longpolling
        location /longpolling {
            proxy_pass http://odoochat;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            proxy_redirect off;
            
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";
            proxy_read_timeout 86400;
        }
        
        # pgAdmin
        location /pgadmin4/ {
            proxy_pass http://pgadmin/;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            proxy_set_header X-Script-Name /pgadmin4;
            proxy_redirect off;
        }
        
        location /pgadmin {
            return 301 http://$host:5050/;
        }
        
        # pgBadger reports
        location /pgbadger {
            alias /usr/share/nginx/html/pgbadger;
            autoindex on;
            autoindex_exact_size off;
            autoindex_localtime on;
            
            location ~* \.(html|css|js|png|jpg|jpeg|gif|ico|svg)$ {
                expires 1d;
                add_header Cache-Control "public, immutable";
            }
        }
        
        # SchemaSpy reports
        location /schemaspy {
            alias /usr/share/nginx/html/schemaspy;
            autoindex on;
            autoindex_exact_size off;
            autoindex_localtime on;
            
            location ~* \.(html|css|js|png|jpg|jpeg|gif|ico|svg)$ {
                expires 1d;
                add_header Cache-Control "public, immutable";
            }
        }
        
        # APIs de Odoo
        location ~ ^/(xmlrpc|jsonrpc|dataset|web/dataset) {
            proxy_pass http://odoo;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
            proxy_redirect off;
        }
        
        # Recursos estáticos de Odoo
        location ~ ^/web/static/ {
            proxy_pass http://odoo;
            proxy_set_header Host $host;
            proxy_cache_valid 200 60m;
            expires 1d;
        }
        
        # Health checks
        location /nginx-health {
            access_log off;
            return 200 "healthy\n";
            add_header Content-Type text/plain;
        }
        
        location /openproject-health {
            rewrite ^/openproject-health /health_checks/default break;
            proxy_pass http://openproject;
            access_log off;
        }
        
        location /itop-health {
            rewrite ^/itop-health / break;
            proxy_pass http://itop;
            access_log off;
        }
    }
}
EOF

# Crear configuración por defecto vacía para sobrescribir la default
echo "4. Creando configuración por defecto vacía..."
cat > config/nginx-conf.d/default.conf << 'EOF'
# Archivo vacío para sobrescribir la configuración por defecto de nginx
# La configuración real está en /etc/nginx/nginx.conf
EOF

# Create pgAdmin servers configuration
echo "Creating pgAdmin servers configuration..."
cat > config/servers.json << 'EOF'
{
    "Servers": {
        "1": {
            "Name": "Odoo PostgreSQL",
            "Group": "ERP Databases",
            "Host": "db",
            "Port": 5432,
            "MaintenanceDB": "postgres",
            "Username": "odoo",
            "SSLMode": "prefer",
            "PassFile": "/tmp/pgpassfile"
        },
        "2": {
            "Name": "OpenProject PostgreSQL",
            "Group": "Project Management",
            "Host": "db",
            "Port": 5432,
            "MaintenanceDB": "postgres",
            "Username": "openproject",
            "SSLMode": "prefer",
            "PassFile": "/tmp/pgpassfile_op"
        }
    }
}
EOF

# Create SchemaSpy properties
echo "Creating SchemaSpy configuration..."
cat > config/schemaspy.properties << 'EOF'
# SchemaSpy Configuration
schemaspy.t=pgsql
schemaspy.dp=/drivers
schemaspy.host=db
schemaspy.port=5432
schemaspy.db=odoo_db
schemaspy.u=odoo
schemaspy.p=odoo_password_2024
schemaspy.s=public
schemaspy.o=/output
schemaspy.vizjs=true
EOF

# Create pgBadger runner script
echo "Creating pgBadger runner script..."
cat > scripts/run_pgbadger.sh << 'EOF'
#!/bin/sh

echo "Starting pgBadger analysis service..."
LOG_DIR="/var/lib/postgresql/data/log"
OUTPUT_DIR="/output"

# Create output directory if it doesn't exist
mkdir -p $OUTPUT_DIR

echo "Waiting for PostgreSQL logs to be available..."
sleep 30

while true; do
    # Check if log directory exists and has log files
    if [ -d "$LOG_DIR" ]; then
        LOG_FILES=$(find $LOG_DIR -name "*.log" 2>/dev/null)
        if [ -n "$LOG_FILES" ]; then
            echo "========================================="
            echo "Generating pgBadger report at $(date)"
            echo "Processing log files from: $LOG_DIR"
            echo "========================================="
            
            # Generate the report
            pgbadger \
                --prefix '%t [%p]: [%l-1] user=%u,db=%d,app=%a,client=%h ' \
                --outdir $OUTPUT_DIR \
                --outfile index.html \
                --format stderr \
                --title "Odoo PostgreSQL Performance Analysis" \
                --jobs 2 \
                --maxlength 20000 \
                --noreport \
                --exclude-query "^(COPY|COMMIT|BEGIN|ROLLBACK|SET|SHOW|VACUUM)" \
                --top 50 \
                --sample 3 \
                $LOG_DIR/*.log 2>&1
            
            if [ $? -eq 0 ]; then
                echo "âœ… Report generated successfully!"
                echo "Report location: $OUTPUT_DIR/index.html"
                echo "Report size: $(du -h $OUTPUT_DIR/index.html | cut -f1)"
            else
                echo "âš ï¸ Warning: Report generation completed with warnings"
            fi
        else
            echo "No log files found in $LOG_DIR yet, waiting..."
        fi
    else
        echo "Log directory $LOG_DIR doesn't exist yet, waiting..."
    fi
    
    echo "Next report will be generated in 1 hour..."
    echo "-----------------------------------------"
    # Generate report every hour
    sleep 3600
done
EOF

# Create SchemaSpy runner script
echo "Creating SchemaSpy runner script..."
cat > scripts/run_schemaspy.sh << 'EOF'
#!/bin/sh

# Configuration
DB_HOST="db"
DB_PORT="5432"
DB_NAME="odoo_db"
DB_USER="odoo"
DB_PASS="odoo_password_2024"

echo "Starting SchemaSpy analysis..."
echo "Waiting for database to be ready..."

# Wait for database to be ready
sleep 30

# Check if we can connect to the database
until PGPASSWORD=$DB_PASS psql -h $DB_HOST -U $DB_USER -d $DB_NAME -c '\q' 2>/dev/null; do
    echo "Waiting for database connection..."
    sleep 5
done

echo "Database is ready!"

while true; do
    echo "Generating SchemaSpy documentation at $(date)"
    
    # Run SchemaSpy and log output to file
    schemaspy \
        -t pgsql11 \
        -host $DB_HOST \
        -port $DB_PORT \
        -db $DB_NAME \
        -u $DB_USER \
        -p $DB_PASS \
        -s public \
        -vizjs \
        -degree 2 \
        -norows \
        -noimplied \
        -cat % \
        -schemaSpec .* > /output/schemaspy.log 2>&1
    
    if [ $? -eq 0 ]; then
        echo "Documentation generated successfully at $(date)"
        echo "Files created in /output/"
        ls -la /output/
    else
        echo "Error generating documentation, check /output/schemaspy.log for details"
        echo "Will retry in 5 minutes..."
        sleep 300
        continue
    fi
    
    echo "Next generation scheduled in 6 hours..."
    sleep 21600
done
EOF

# Create sample Odoo module
echo "Creating sample Odoo module..."
cat > extra-addons/custom_module/__init__.py << 'EOF'
# -*- coding: utf-8 -*-
from . import models
EOF

cat > extra-addons/custom_module/__manifest__.py << 'EOF'
# -*- coding: utf-8 -*-
{
    'name': "Custom Module",
    'summary': """Custom Odoo Module""",
    'description': """
        Custom module for Odoo 17
    """,
    'author': "Your Company",
    'website': "https://www.yourcompany.com",
    'category': 'Uncategorized',
    'version': '17.0.0.1',
    'depends': ['base'],
    'data': [],
    'demo': [],
    'installable': True,
    'application': False,
    'auto_install': False,
}
EOF

# Create dashboard HTML
echo "Creating dashboard HTML..."
cat > nginx_html/index.html << 'EOF'
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Odoo Docker Lab Dashboard</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 20px;
        }
        .container {
            background: white;
            border-radius: 20px;
            box-shadow: 0 20px 60px rgba(0,0,0,0.3);
            padding: 40px;
            max-width: 1100px;
            width: 100%;
        }
        h1 {
            color: #333;
            margin-bottom: 10px;
            font-size: 2.5em;
            text-align: center;
        }
        .subtitle {
            color: #666;
            margin-bottom: 30px;
            font-size: 1.2em;
            text-align: center;
        }
        .services {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
            gap: 20px;
            margin-top: 30px;
        }
        .service-card {
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            border-radius: 15px;
            padding: 25px;
            text-align: center;
            transition: transform 0.3s ease;
            cursor: pointer;
            text-decoration: none;
            color: white;
            position: relative;
        }
        .service-card.openproject {
            background: linear-gradient(135deg, #00b4d8 0%, #0077b6 100%);
        }
        .service-card.itop {
            background: linear-gradient(135deg, #f72585 0%, #b5179e 100%);
        }
        .service-card:hover {
            transform: translateY(-5px);
            box-shadow: 0 15px 40px rgba(0,0,0,0.3);
            text-decoration: none;
            color: white;
        }
        .service-card h3 {
            color: white;
            margin-bottom: 15px;
            font-size: 1.5em;
        }
        .service-card p {
            color: rgba(255,255,255,0.9);
            line-height: 1.5;
        }
        .port {
            color: rgba(255,255,255,0.7);
            font-size: 0.9em;
            margin-top: 8px;
        }
        .new-badge {
            position: absolute;
            top: -10px;
            right: -10px;
            background: #ff6b6b;
            color: white;
            padding: 5px 10px;
            border-radius: 20px;
            font-size: 0.8em;
            font-weight: bold;
            animation: pulse 2s infinite;
        }
        .status {
            margin-top: 40px;
            padding: 25px;
            background: #f8f9fa;
            border-radius: 15px;
        }
        .status h3 {
            color: #333;
            margin-bottom: 20px;
        }
        .status-item {
            display: flex;
            justify-content: space-between;
            align-items: center;
            padding: 12px 0;
            border-bottom: 1px solid #e0e0e0;
        }
        .status-item:last-child { border-bottom: none; }
        .status-indicator {
            width: 12px;
            height: 12px;
            border-radius: 50%;
            background: #4caf50;
            display: inline-block;
            margin-left: 10px;
            animation: pulse 2s infinite;
        }
        @keyframes pulse {
            0% { opacity: 1; }
            50% { opacity: 0.5; }
            100% { opacity: 1; }
        }
        .commands {
            margin-top: 30px;
            padding: 20px;
            background: #e3f2fd;
            border-radius: 10px;
            border-left: 4px solid #2196f3;
        }
        .commands h3 { color: #1976d2; margin-bottom: 15px; }
        .command-item {
            background: #263238;
            color: #4caf50;
            padding: 8px 12px;
            border-radius: 5px;
            font-family: 'Courier New', monospace;
            margin: 5px 0;
            font-size: 0.9em;
        }
        .credentials-section {
            margin-top: 30px;
            padding: 20px;
            background: #fff3cd;
            border-radius: 10px;
            border-left: 4px solid #ffc107;
            display: none;
        }
        .credentials-section h3 { 
            color: #856404; 
            margin-bottom: 15px; 
            text-align: center;
        }
        .credentials-section p {
            background: #fff;
            padding: 10px;
            border-radius: 5px;
            margin: 5px 0;
            font-family: 'Courier New', monospace;
            font-size: 0.9em;
            border-left: 3px solid #ffc107;
        }
        .unlock-btn {
            display: block;
            margin: 20px auto;
            padding: 12px 24px;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            border: none;
            border-radius: 10px;
            font-size: 1.1em;
            cursor: pointer;
            transition: transform 0.3s ease;
        }
        .unlock-btn:hover {
            transform: translateY(-2px);
        }
        .section-title {
            color: #333;
            margin-top: 30px;
            margin-bottom: 15px;
            font-size: 1.3em;
            border-bottom: 2px solid #667eea;
            padding-bottom: 5px;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>🚀 Odoo Docker Lab</h1>
        <p class="subtitle">Environment Management Dashboard</p>
        
        <h2 class="section-title">🏢 Aplicaciones Empresariales</h2>
        <div class="services">
            <a href="/web" class="service-card" target="_blank">
                <h3>📊 Odoo ERP</h3>
                <p>Sistema de Gestión Empresarial</p>
                <div class="port">Puerto: 8069</div>
            </a>
            
            <a href="/openproject" class="service-card openproject" target="_blank">
                <h3>📋 OpenProject</h3>
                <p>Gestión de Proyectos y Tareas</p>
                <div class="port">Puerto: 8080</div>
            </a>
            
            <a href="/itop" class="service-card itop" target="_blank">
                <span class="new-badge">NUEVO</span>
                <h3>🎫 iTop ITSM</h3>
                <p>IT Service Management</p>
                <div class="port">Puerto: 8081</div>
            </a>
            
            <a href="http://localhost:8069" class="service-card" target="_blank">
                <h3>🌐 Odoo Directo</h3>
                <p>Acceso directo sin proxy</p>
                <div class="port">Puerto: 8069</div>
            </a>
            
            <a href="http://localhost:8080" class="service-card openproject" target="_blank">
                <h3>🔗 OpenProject Directo</h3>
                <p>Acceso directo sin proxy</p>
                <div class="port">Puerto: 8080</div>
            </a>
            
            <a href="http://localhost:8081" class="service-card itop" target="_blank">
                <h3>🔧 iTop Directo</h3>
                <p>Acceso directo sin proxy</p>
                <div class="port">Puerto: 8081</div>
            </a>
        </div>
        
        <h2 class="section-title">🛠 Herramientas de Administración</h2>
        <div class="services">
            <a href="http://localhost:5050" class="service-card" target="_blank">
                <h3>🗄 pgAdmin</h3>
                <p>Administrador PostgreSQL</p>
                <div class="port">Puerto: 5050</div>
            </a>
            
            <a href="/pgbadger" class="service-card" target="_blank">
                <h3>📈 pgBadger</h3>
                <p>Análisis de Performance PostgreSQL</p>
                <div class="port">Reportes automáticos</div>
            </a>
            
            <a href="/schemaspy" class="service-card" target="_blank">
                <h3>📋 SchemaSpy</h3>
                <p>Documentación de Base de Datos</p>
                <div class="port">Documentación automática</div>
            </a>
            
            <a href="#" class="service-card" onclick="alert('PostgreSQL: localhost:5432\nMariaDB: localhost:3306')">
                <h3>🛢 Bases de Datos</h3>
                <p>PostgreSQL + MariaDB</p>
                <div class="port">Puertos: 5432 / 3306</div>
            </a>
        </div>
        
        <div class="status">
            <h3>Estado de Servicios</h3>
            <div class="status-item">
                <span><strong>PostgreSQL Database</strong></span>
                <span>Running <span class="status-indicator"></span></span>
            </div>
            <div class="status-item">
                <span><strong>MariaDB Database</strong></span>
                <span>Running <span class="status-indicator"></span></span>
            </div>
            <div class="status-item">
                <span><strong>Odoo Application</strong></span>
                <span>Running <span class="status-indicator"></span></span>
            </div>
            <div class="status-item">
                <span><strong>OpenProject SGPCA</strong></span>
                <span>Running <span class="status-indicator"></span></span>
            </div>
            <div class="status-item">
                <span><strong>iTop ITSM</strong></span>
                <span>Running <span class="status-indicator"></span></span>
            </div>
            <div class="status-item">
                <span><strong>Nginx Proxy</strong></span>
                <span>Running <span class="status-indicator"></span></span>
            </div>
            <div class="status-item">
                <span><strong>pgAdmin Interface</strong></span>
                <span>Running <span class="status-indicator"></span></span>
            </div>
            <div class="status-item">
                <span><strong>pgBadger Reports</strong></span>
                <span>Generating <span class="status-indicator"></span></span>
            </div>
            <div class="status-item">
                <span><strong>SchemaSpy Docs</strong></span>
                <span>Generating <span class="status-indicator"></span></span>
            </div>
        </div>

        <div class="commands">
            <h3>Comandos Útiles</h3>
            <div class="command-item">docker build -t my_schemaspy_custom:latest .</div>
            <div class="command-item">docker compose up -d --build</div>
            <div class="command-item">Esperar de 5 a 10 minutos</div>
            <div class="command-item">docker exec -it itop_app bash</div>
            <div class="command-item">sudo chmod -R 777 /var/www/html/env-production</div>
            <div class="command-item">Instalamos iTop a nuestra convenencia con las credenciales anteriores y BBDD</div>
            <div class="command-item">sudo chmod -R 755 /var/www/html/env-production</div>
            <div class="command-item">docker compose logs -f itop</div>
            <div class="command-item">docker compose restart nginx</div>
            <div class="command-item">docker compose ps</div>
            <div class="command-item">docker compose down -v</div>
        </div>

        <button class="unlock-btn" onclick="unlockCredentials()">🔓 Desbloquear Credenciales</button>

        <div id="credentials-section" class="credentials-section">
            <h3>Credenciales por Defecto</h3>
            <div id="creds-container"></div>
        </div>
    </div>

    <script>
        setInterval(() => {
            const indicators = document.querySelectorAll('.status-indicator');
            indicators.forEach(indicator => {
                indicator.style.background = Math.random() > 0.1 ? '#4caf50' : '#ff9800';
            });
        }, 5000);

        function unlockCredentials() {
            const masterPass = atob('YWRtaW5fbWFzdGVyXzIwMjQ=');
            const inputPass = prompt('Ingresa la contraseña maestra para ver las credenciales:');
            
            if (inputPass === masterPass) {
                const credsSection = document.getElementById('credentials-section');
                credsSection.style.display = 'block';
                
                if (document.getElementById('creds-container').children.length === 0) {
                    const credsContainer = document.getElementById('creds-container');
                    
                    const credentials = [
                        'PHN0cm9uZz5PZG9vOjwvc3Ryb25nPiBhZG1pbkBleGFtcGxlLmNvbSAvIGFkbWluX3Bhc3N3b3JkXzIwMjQ=',
                        'PHN0cm9uZz5wZ0FkbWluOjwvc3Ryb25nPiBhZG1pbkBwZ2FkbWluLmNvbSAvIHBnYWRtaW5fcGFzc3dvcmRfMjAyNA==',
                        'PHN0cm9uZz5Qb3N0Z3JlU1FMOjwvc3Ryb25nPiBvZG9vIC8gb2Rvb19wYXNzd29yZF8yMDI0',
                        'PHN0cm9uZz5PcGVuUHJvamVjdDo8L3N0cm9uZz4gYWRtaW5Ab3BlbnByb2plY3QubG9jYWwgLyBvcGVucHJvamVjdF9hZG1pbl8yMDI0',
                        'PHN0cm9uZz5pVG9wOjwvc3Ryb25nPiBhZG1pbiAvIGl0b3BfYWRtaW5fMjAyNA==',
                        'PHN0cm9uZz5NYXJpYURCIFJvb3Q6PC9zdHJvbmc+IHJvb3QgLyBtYXJpYWRiX3Jvb3RfMjAyNA=='
                    ];
                    
                    credentials.forEach(cred => {
                        const p = document.createElement('p');
                        p.innerHTML = atob(cred);
                        credsContainer.appendChild(p);
                    });
                }
            } else {
                alert('Contraseña incorrecta. Intenta de nuevo.');
            }
        }
    </script>
</body>
</html>
EOF

echo "Dashboard HTML creado en nginx_html/index.html"

# Set permissions for scripts
echo "Setting permissions..."
chmod +x scripts/run_pgbadger.sh
chmod +x scripts/run_schemaspy.sh
chmod +x nginx_html/index.html
chmod 644 config/*.conf
chmod 644 config/*.cnf
chmod 644 config/*.json
chmod 644 config/*.properties
chmod -R 755 extra-addons/

echo "========================================="
echo "Environment setup completed!"
echo "========================================="
echo ""
echo "Next steps: sudo su"
echo "1. Review the .env file and adjust credentials if needed"
echo "2. Run: docker build -t my_schemaspy_custom:latest ."
echo "3. Run: docker compose up -d --build"
echo "4. Wait for services to initialize (about 1-2 minutes)"
echo ""
echo "Access URLs:"
echo "- Dashboard: http://localhost"
echo "- Odoo: http://localhost:8069 or http://localhost/web"
echo "- pgAdmin: http://localhost:5050"
echo "- OpenProject: http://localhost/openproject o http://localhost:8080"
echo "- iTop Directo: http://localhost:8081"
echo "- pgBadger Reports: http://localhost/pgbadger"
echo "- SchemaSpy Docs: http://localhost/schemaspy"
echo ""
echo "Default Credentials:"
echo "- Odoo Admin: admin@example.com / admin_password_2024"
echo "- pgAdmin: admin@pgadmin.com / pgadmin_password_2024"
echo "- PostgreSQL: odoo / odoo_password_2024"
echo "- PostgreSQL: itop / itop_admin_2024"
echo "========================================="
echo "Notas importantes sobre OpenProject:"
echo "========================================="
echo ""
echo "- La primera vez tomará 5-10 minutos en inicializar completamente"
echo "- El usuario admin se creará automáticamente con las credenciales del .env"
echo "- OpenProject utilizará su propia base de datos: openproject_db"
echo "- Memcached se usa para mejorar el rendimiento"
echo "- Los backups de OpenProject se guardarán en backups/openproject/"
echo ""
echo "Credenciales de OpenProject:"
echo "- Usuario: admin"
echo "- Email: admin@openproject.local"
echo "- Password: openproject_admin_2024"
echo ""
echo "========================================="
echo "⚠️  IMPORTANTE:"
echo "- iTop puede tardar 2-3 minutos en inicializar"
echo "INGREAR A LA TERMINAL DE ITOP"
echo "- docker ps --> visualizamos el nombre de iTop"
echo "- Run: docker exec -it itop_app bash"
echo "- sudo chmod -R 777 /var/www/html/env-production"
echo "- La primera vez creará las tablas en MariaDB e instalamos a nuestra conveniencia"
echo "- sudo chmod -R 755 /var/www/html/env-production"
echo "- Revisa los logs con: docker compose logs -f [name_service]"
echo "========================================="
