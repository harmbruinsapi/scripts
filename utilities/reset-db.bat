@echo off
echo Resetting PostgreSQL database...

:: Drop and recreate the database
set PGPASSWORD=30Welkom2000_MM
psql -h 192.168.213.102 -U postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = 'postgres' AND pid <> pg_backend_pid();"
psql -h 192.168.213.102 -U postgres -d postgres -c "DROP DATABASE IF EXISTS postgres;"
echo Database 'postgres' dropped (if it existed).
psql -h 192.168.213.102 -U postgres -c "CREATE DATABASE postgres;"
set PGPASSWORD=

echo Database reset complete.