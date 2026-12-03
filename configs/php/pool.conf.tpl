; Pool PHP-FPM dédié — un utilisateur système par site (cloisonnement)
[{{POOL_NAME}}]
user = {{POOL_USER}}
group = {{POOL_USER}}
listen = /run/php/{{POOL_NAME}}.sock
listen.owner = www-data
listen.group = www-data
listen.mode = 0660

pm = dynamic
pm.max_children = {{POOL_MAX_CHILDREN}}
pm.start_servers = 4
pm.min_spare_servers = 2
pm.max_spare_servers = 8
pm.max_requests = 500
pm.status_path = /status
request_terminate_timeout = 60s
request_slowlog_timeout = 5s
slowlog = /var/log/php-fpm/{{POOL_NAME}}-slow.log

; Le site ne peut lire/écrire que dans son propre dossier + /tmp dédié
php_admin_value[open_basedir] = /srv/www/{{SITE_DIR}}/:/var/lib/php/{{POOL_NAME}}/:/usr/share/php/
php_admin_value[upload_tmp_dir] = /var/lib/php/{{POOL_NAME}}
php_admin_value[session.save_path] = /var/lib/php/{{POOL_NAME}}
php_admin_value[error_log] = /var/log/php-fpm/{{POOL_NAME}}-error.log
php_admin_flag[log_errors] = on
env[TMPDIR] = /var/lib/php/{{POOL_NAME}}
