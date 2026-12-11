oNS=xxx-redis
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
 | xargs -r oc delete volumesnapshotcontent --wait=false 
 oc get volumesnapshotcontent -o json \
 | jq -r '.items[] | select(.metadata.deletionTimestamp!=null) | .metadata.name' \
 | xargs -r -I{} oc patch volumesnapshotcontent {} --type=merge -p '{"metadata":{"finalizers":null}}'

oc get volumesnapshot -n xxxxx -o json \
 | jq -r '.items[] | select(.metadata.deletionTimestamp!=null) | .metadata.name' \
 | xargs -r -I{} oc patch volumesnapshot {} -n apigee --type=merge -p '{"metadata":{"finalizers":null}}'

oc get volumesnapshot -n xxxx
oc get volumesnapshotcontent | wc -l

oc get vsc -o json | jq -r --argjson k 30 '[.items[] | select(.status.readyToUse==true and .spec.volumeSnapshotRef.namespace=="apigee" and .spec.source.volumeHandle!=null)] | group_by(.spec.source.volumeHandle)[] | sort_by(.metadata.creationTimestamp) | if length>$k then .[:length-$k][] else empty end | "\(.metadata.name) \(.spec.volumeSnapshotRef.name)"' > viejos.txt
wc -l viejos.txt; head -3 viejos.txt

head -1 viejos.txt | while read vsc vs; do
  oc patch vsc $vsc --type=merge -p '{"spec":{"deletionPolicy":"Delete"}}'
  oc delete volumesnapshot -n xxxxx $vs --ignore-not-found
  oc delete vsc $vsc --ignore-not-found
done

ibmcloud is snapshots --output json | jq -r 'group_by(.source_volume.name)[] | "\(.[0].source_volume.name) \(length)"'

tail -n +2 viejos.txt | while read vsc vs; do
  oc patch vsc $vsc --type=merge -p '{"spec":{"deletionPolicy":"Delete"}}'
  oc delete volumesnapshot -n xxxxx $vs --ignore-not-found --wait=false
  oc delete vsc $vsc --ignore-not-found --wait=false
done

oc get cronjob -n xxxx
oc create job -n xxxxx --from=cronjob/<nombre-cronjob> test-snap-manual
oc get volumesnapshot -n xxxxxx -w

VOL=$(oc get pv $(oc get pvc -n apigee cassandra-data-apigee-cassandra-default-1 -o jsonpath='{.spec.volumeName}') -o jsonpath='{.spec.csi.volumeHandle}')
echo $VOL
ibmcloud is snapshots --output json | jq --arg v "$VOL" '[.[] | select(.source_volume.id==$v)] | {total: length, estados: (group_by(.lifecycle_state) | map({(.[0].lifecycle_state): length}) | add)}'

oc get vsc -o json | jq -r '.items[] | select(.spec.volumeSnapshotRef.name|test("20261211(161101|184413)")) | "\(.spec.volumeSnapshotRef.name) handle=\(.status.snapshotHandle) err=\(.status.error.message)"'



oc logs -n kube-system deploy/ibm-vpc-block-csi-controller --all-containers --since=30m | grep -iE "too many|rate|429|GST965" | tail -20

oc get vsc -o json | jq '[.items[] | select(.metadata.deletionTimestamp!=null)] | length'

oc get vsc -o json | jq -r '.items[] | select(.metadata.deletionTimestamp!=null) | .metadata.name' | xargs -r -I{} oc patch vsc {} --type=merge -p '{"spec":{"deletionPolicy":"Retain"}}'

oc get vsc -o json | jq -r '.items[] | select(.metadata.deletionTimestamp!=null) | .metadata.name' | xargs -r -P 20 -I{} oc patch vsc {} --type=merge -p '{"spec":{"deletionPolicy":"Retain"}}'


oc get vsc -o json | jq '[.items[] | select(.metadata.deletionTimestamp!=null and .spec.deletionPolicy=="Delete")] | length'

oc get volumesnapshot -n apigee -o json | jq -r '.items[] | select(.metadata.deletionTimestamp!=null) | .metadata.name' | xargs -r -P 20 -I{} oc patch volumesnapshot {} -n apigee --type=merge -p '{"metadata":{"finalizers":null}}'

oc get vsc -o json | jq -r '.items[] | select(.metadata.deletionTimestamp!=null) | .metadata.name' | xargs -r -P 20 -I{} oc patch vsc {} --type=merge -p '{"metadata":{"finalizers":null}}'

ibmcloud is snapshots --limit 1

oc get vsc -o json | jq -r '.items[] | select(.spec.volumeSnapshotRef.name|test("20261211")) | "\(.spec.volumeSnapshotRef.name) handle=\(.status.snapshotHandle) ready=\(.status.readyToUse)"' | sort


oc logs -n kube-system deploy/ibm-vpc-block-csi-controller -c csi-snapshotter --since=10m | grep -E "GRPC (call|response)|error" | tail -15

oc logs -n kube-system deploy/ibm-vpc-block-csi-controller -c csi-snapshotter --since=15m | grep -E "211959|GRPC|rror" | tail -20



