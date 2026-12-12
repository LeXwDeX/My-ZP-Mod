set -euo pipefail
cd /DATA/AppData/ProjectZomboid
deadline=$((SECONDS+240))
until docker logs projectzomboid-pz-1 2>&1 | grep -F '*** SERVER STARTED' >/dev/null; do
  if (( SECONDS > deadline )) || [[ "$(docker inspect -f '{{.State.Status}}' projectzomboid-pz-1)" != running ]]; then
    echo "Restored server not ready"
    exit 1
  fi
  sleep 4
done
python3 deploy/check-load.py
python3 deploy/rcon.py players | grep -Ei 'Players connected\s*\(0\)'
if docker logs projectzomboid-pz-1 2>&1 | grep -F 'FileNotFoundException:' | grep -i 'holdingtacticaltorchleft'; then
  echo "Workshop animation path check failed"
  exit 1
fi
systemctl enable --now projectzomboid.service
systemctl is-enabled projectzomboid.service
systemctl is-active projectzomboid.service
python3 deploy/rcon.py players | grep -Ei 'Players connected\s*\(0\)'
docker inspect --format 'RAM={{.HostConfig.Memory}} Combined={{.HostConfig.MemorySwap}} Parent={{.HostConfig.CgroupParent}}' projectzomboid-pz-1
cat /sys/fs/cgroup/projectzomboid.slice/memory.max /sys/fs/cgroup/projectzomboid.slice/memory.swap.max
swapon --show
find /DATA/Backup/ProjectZomboid/automatic/startup -maxdepth 1 -type f -printf 'Automatic backup: %f (%s bytes)\n'
docker stats --no-stream --format '{{.Name}} memory={{.MemUsage}}' projectzomboid-pz-1
echo 'RESTORED SERVER VERIFIED'
