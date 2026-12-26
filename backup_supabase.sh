
#!/bin/bash

set -euo pipefail
umask 077

# ==========================================
# SUPABASE BACKUP SCRIPT
# ==========================================

read -rp "Enter Supabase project reference: " PROJECT_REF

TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
BACKUP_DIR="$HOME/Desktop/Supabase_Backups/${PROJECT_REF}_${TIMESTAMP}"

# Check prerequisites
command -v supabase >/dev/null 2>&1 || {
    echo "Supabase CLI is not installed."
    exit 1
}

docker info >/dev/null 2>&1 || {
    echo "Please start Docker Desktop."
    exit 1
}

# Create backup directory
mkdir -p "$BACKUP_DIR"
cd "$BACKUP_DIR"

echo "Backup location: $BACKUP_DIR"

# Authenticate
echo "Logging into Supabase..."
supabase login

# Initialise local configuration
supabase init

# Link remote project
echo "Linking Supabase project..."
supabase link --project-ref "$PROJECT_REF"

# Backup database roles
echo "Backing up database roles..."
supabase db dump \
    --linked \
    --role-only \
    -f roles.sql

# Backup database schema
echo "Backing up database schema..."
supabase db dump \
    --linked \
    -f schema.sql

# Backup database records
echo "Backing up database records..."
supabase db dump \
    --linked \
    --data-only \
    --use-copy \
    -f data.sql

# Download Edge Functions
echo "Downloading Edge Functions..."

if supabase functions download \
    --project-ref "$PROJECT_REF"; then
    echo "Edge Functions downloaded."
else
    echo "WARNING: Edge Functions download failed."
    echo "Verify and download them separately."
fi

# Verify SQL files exist and are not empty
for FILE in roles.sql schema.sql data.sql; do
    if [ ! -s "$FILE" ]; then
        echo "ERROR: $FILE is missing or empty."
        exit 1
    fi
done

# Create backup information
cat > BACKUP_INFO.txt <<EOF
Supabase Project Backup

Project Reference: $PROJECT_REF
Backup Date: $(date)

Included:
- Database roles
- Database schema
- Database records
- Edge Functions (if download succeeded)

Requires separate verification or backup:
- Storage bucket files
- Authentication users and settings
- Edge Function secrets
- Custom managed-schema changes
- Project configuration
- API keys and external integrations

Do not delete the original project until
a successful test restoration is completed.
EOF

# Generate file checksums
shasum -a 256 roles.sql schema.sql data.sql > SHA256SUMS.txt

# Compress backup
echo "Creating compressed backup..."

cd "$(dirname "$BACKUP_DIR")"

tar -czf "${BACKUP_DIR}.tar.gz" \
    "$(basename "$BACKUP_DIR")"

# Verify archive readability
tar -tzf "${BACKUP_DIR}.tar.gz" >/dev/null

echo ""
echo "=========================================="
echo "DATABASE BACKUP COMPLETED"
echo "=========================================="
echo ""
echo "Backup folder:"
echo "$BACKUP_DIR"
echo ""
echo "Compressed backup:"
echo "${BACKUP_DIR}.tar.gz"
echo ""
echo "IMPORTANT:"
echo "Back up storage files and settings separately."
echo "Test restoration before deleting the project."

open "$BACKUP_DIR"
