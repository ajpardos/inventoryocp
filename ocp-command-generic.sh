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


mkdir -p bkp-redis-uat && cd bkp-redis-uat
for r in rec redb sub csv operatorgroup; do oc get $r -n $NS -o yaml > $r.yaml; done
oc get secret rec cert-console-bra-uat cert-rec-bra-uat -n $NS -o yaml > secrets.yaml
oc patch redb braredisdbuat -n $NS --type merge -p '{"spec":{"replication":true}}'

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

oc patch redb braredisdbuat -n $NS --type merge -p '{"spec":{"redisVersion":"8.2"}}'
oc exec rec-0 -c redis-enterprise-node -n $NS -- rladmin status databases extra all