NS=xxx-redis
oc version
oc get sub,installplan -n $NS
oc get packagemanifest redis-enterprise-operator-cert -o jsonpath='{range .status.channels[*]}{.name}{" → "}{.currentCSV}{"\n"}{end}'
oc get rec -n $NS        # LICENSE STATE
oc get rec rec -n $NS -o yaml | grep -E -A6 'redisEnterpriseImageSpec|upgradeSpec|redisUpgradePolicy|userDefinedModules'
oc get redb xxxxxx -n $NS -o jsonpath='{.spec.redisVersion}{"  "}{.spec.moduleList}{"\n"}'
oc get scc | grep redis
# Versión real de la DB
rladmin status databases extra all

# ¿El bundle 8.2.0-19.1 acepta saltar desde 7.8.6? (lo que falló en dev)
oc get packagemanifest redis-enterprise-operator-cert -o jsonpath='{.status.channels[?(@.name=="production")].currentCSVDesc.annotations.olm\.skipRange}{"\n"}'
oc get packagemanifest redis-enterprise-operator-cert -o jsonpath='{range .status.channels[?(@.name=="production")].entries[*]}{.name}{"\n"}{end}'


mkdir -p bkp-redis && cd bkp-redis
for r in rec redb sub csv operatorgroup; do oc get $r -n $NS -o yaml > $r.yaml; done
oc get secret rec cert-console-bra-uat cert-rec-bra-uat -n $NS -o yaml > secrets.yaml
oc patch redb xxxxxcc -n $NS --type merge -p '{"spec":{"replication":true}}'

oc get csv redis-enterprise-operator.v8.2.0-19.1 -n $NS -o jsonpath='{range .spec.relatedImages[*]}{.image}{"\n"}{end}' | grep redis-enterprise:
oc patch rec rec -n $NS --type merge -p '{"spec":{"redisEnterpriseImageSpec":{"versionTag":"8.2.0-125.19"}}}'
oc rollout status sts rec -n $NS
oc get rec -n $NS          # Upgrade → Running

oc delete installplan --all -n $NS
oc delete sub redis-enterprise-operator-cert -n $NS
oc delete csv redis-enterprise-operator.v7.8.6-3.2 -n $NS
oc get rec,pods -n $NS     # el REC y los pods rec-* deben seguir arriba

oc get csv redis-enterprise-operator.v8.2.0-19.1 -n $NS -o jsonpath='{range .spec.relatedImages[*]}{.image}{"\n"}{end}' | grep redis-enterprise:
oc patch rec rec -n $NS --type merge -p '{"spec":{"redisEnterpriseImageSpec":{"versionTag":"8.2.0-125.19"}}}'
oc rollout status sts rec -n $NS
oc get rec -n $NS          # Upgrade → Running

oc patch redb nombredb -n $NS --type merge -p '{"spec":{"redisVersion":"8.2"}}'
oc exec rec-0 -c redis-enterprise-node -n $NS -- rladmin status databases extra all

oc get volumesnapshot -n xxxx -o yaml > vs-xxxx-backup-$(date +%F).yaml
oc get volumesnapshotcontent -o yaml > vsc-backup-$(date +%F).yaml

# VolumeSnapshots en  que no están listos
oc get volumesnapshot -n xxxxx -o json | jq -r '.items[] | select(.status.readyToUse!=true) | .metadata.name'

# Contents que nunca obtuvieron snapshot en 
oc get volumesnapshotcontent -o json | jq -r '.items[] | select(.status.snapshotHandle==null) | .metadata.name'

oc get volumesnapshot -n xxxxx -o json \
 | jq -r '.items[] | select(.status.readyToUse!=true) | .metadata.name' \
 | xargs -r oc delete volumesnapshot -n xxxx --wait=false

oc get volumesnapshotcontent -o json \
 | jq -r '.items[] | select(.status.snapshotHandle==null) | .metadata.name' \
 | xargs -r oc delete volumesnapshotcontent --wait=falseoc get volumesnapshotcontent -o json \
 | jq -r '.items[] | select(.metadata.deletionTimestamp!=null) | .metadata.name' \
 | xargs -r -I{} oc patch volumesnapshotcontent {} --type=merge -p '{"metadata":{"finalizers":null}}'

oc get volumesnapshot -n apigee -o json \
 | jq -r '.items[] | select(.metadata.deletionTimestamp!=null) | .metadata.name' \
 | xargs -r -I{} oc patch volumesnapshot {} -n apigee --type=merge -p '{"metadata":{"finalizers":null}}'

oc get volumesnapshot -n xxxx
oc get volumesnapshotcontent | wc -l



