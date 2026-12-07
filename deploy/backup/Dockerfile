# Sidecar backup Postgres -> Cloudflare R2 (Opini Portal, staging).
# Klien PG 17 (sama dengan server pgvector/pgvector:pg17) + AWS CLI untuk endpoint S3-compatible R2.
FROM postgres:17-alpine
RUN apk add --no-cache aws-cli tzdata
COPY backup.sh /usr/local/bin/backup.sh
RUN chmod +x /usr/local/bin/backup.sh
ENTRYPOINT ["/usr/local/bin/backup.sh"]
CMD ["loop"]
