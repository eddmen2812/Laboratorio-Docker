FROM schemaspy/schemaspy:latest

USER root

RUN apt-get update && apt-get install -y postgresql-client && rm -rf /var/lib/apt/lists/*

USER 1000

