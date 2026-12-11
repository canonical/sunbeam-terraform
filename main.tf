# Terraform manifest for deployment of OpenStack Sunbeam
#
# Copyright (c) 2022 Canonical Ltd.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#    http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
# implied.
# See the License for the specific language governing permissions and
# limitations under the License.

terraform {
  required_providers {
    juju = {
      source  = "juju/juju"
      version = "= 2.3.1"
    }
  }
}

provider "juju" {
  offering_controllers = {
    for name, config in var.remote-controllers : name => {
      controller_addresses = config.controller_addresses
      username             = config.username
      password             = config.password
      ca_certificate       = config.ca_certificate
    }
  }
}

locals {
  mysql-services = {
    keystone   = var.many-mysql ? { "configs" : lookup(var.mysql-config-map, "keystone", {}), "storages" : lookup(var.mysql-storage-map, "keystone", {}) } : null,
    glance     = var.many-mysql ? { "configs" : lookup(var.mysql-config-map, "glance", {}), "storages" : lookup(var.mysql-storage-map, "glance", {}) } : null,
    nova       = var.many-mysql ? { "configs" : lookup(var.mysql-config-map, "nova", {}), "storages" : lookup(var.mysql-storage-map, "nova", {}) } : null,
    neutron    = var.many-mysql ? { "configs" : lookup(var.mysql-config-map, "neutron", {}), "storages" : lookup(var.mysql-storage-map, "neutron", {}) } : null,
    placement  = var.many-mysql ? { "configs" : lookup(var.mysql-config-map, "placement", {}), "storages" : lookup(var.mysql-storage-map, "placement", {}) } : null,
    cinder     = var.many-mysql ? { "configs" : lookup(var.mysql-config-map, "cinder", {}), "storages" : lookup(var.mysql-storage-map, "cinder", {}) } : null,
    horizon    = var.many-mysql ? { "configs" : lookup(var.mysql-config-map, "horizon", {}), "storages" : lookup(var.mysql-storage-map, "horizon", {}) } : null,
    heat       = var.many-mysql && var.enable-heat ? { "configs" : lookup(var.mysql-config-map, "heat", {}), "storages" : lookup(var.mysql-storage-map, "heat", {}) } : null,
    ironic     = var.many-mysql && var.enable-ironic ? { "configs" : lookup(var.mysql-config-map, "ironic", {}), "storages" : lookup(var.mysql-storage-map, "ironic", {}) } : null,
    magnum     = var.many-mysql && var.enable-magnum ? { "configs" : lookup(var.mysql-config-map, "magnum", {}), "storages" : lookup(var.mysql-storage-map, "magnum", {}) } : null,
    manila     = var.many-mysql && var.enable-manila ? { "configs" : lookup(var.mysql-config-map, "manila", {}), "storages" : lookup(var.mysql-storage-map, "manila", {}) } : null,
    aodh       = var.many-mysql && var.enable-telemetry ? { "configs" : lookup(var.mysql-config-map, "aodh", {}), "storages" : lookup(var.mysql-storage-map, "aodh", {}) } : null,
    gnocchi    = var.many-mysql && var.enable-telemetry ? { "configs" : lookup(var.mysql-config-map, "gnocchi", {}), "storages" : lookup(var.mysql-storage-map, "gnocchi", {}) } : null,
    octavia    = var.many-mysql && var.enable-octavia ? { "configs" : lookup(var.mysql-config-map, "octavia", {}), "storages" : lookup(var.mysql-storage-map, "octavia", {}) } : null,
    designate  = var.many-mysql && var.enable-designate ? { "configs" : lookup(var.mysql-config-map, "designate", {}), "storages" : lookup(var.mysql-storage-map, "designate", {}) } : null,
    barbican   = var.many-mysql && var.enable-barbican ? { "configs" : lookup(var.mysql-config-map, "barbican", {}), "storages" : lookup(var.mysql-storage-map, "barbican", {}) } : null,
    watcher    = var.many-mysql && var.enable-watcher ? { "configs" : lookup(var.mysql-config-map, "watcher", {}), "storages" : lookup(var.mysql-storage-map, "watcher", {}) } : null,
    masakari   = var.many-mysql && var.enable-masakari ? { "configs" : lookup(var.mysql-config-map, "masakari", {}), "storages" : lookup(var.mysql-storage-map, "masakari", {}) } : null,
    cloudkitty = var.many-mysql && var.enable-cloudkitty ? { "configs" : lookup(var.mysql-config-map, "cloudkitty", {}), "storages" : lookup(var.mysql-storage-map, "cloudkitty", {}) } : null,
  }
  single-mysql = "mysql"
  mysql = {
    for k, v in local.mysql-services : k => v != null ? "${k}-mysql" : local.single-mysql
  }
  observability-agent-name       = length(juju_application.observability-agent) > 0 ? juju_application.observability-agent[0].name : null
  observability-agent-infra-name = length(juju_application.observability-agent-infra) > 0 ? juju_application.observability-agent-infra[0].name : null
  # The name of the Keystone application belonging to this cluster, used for Juju integrations.
  # In multi-region environments, Keystone will only run on the region controller
  # and the secondary region will consume the external Juju offers.
  keystone-service-name = var.is-secondary-region ? "" : "keystone"

  # The name of the Traefik application, used for Juju integration.
  # This applies to "standard" API services that are not expected to run on
  # region controllers.
  standard-internal-traefik-name = var.is-region-controller ? "" : "traefik"
  standard-public-traefik-name   = var.is-region-controller ? "" : "traefik-public"

  # The name of the Traefik application, used for Juju integration.
  # This applies to API services that are expected to run on region controllers,
  # such as Keystone and Horizon.
  controller-internal-traefik-name = var.is-secondary-region ? "" : "traefik"
  controller-public-traefik-name   = var.is-secondary-region ? "" : "traefik-public"
}

data "juju_offer" "microceph" {
  count = var.enable-ceph ? 1 : 0
  url   = var.ceph-offer-url
}

data "juju_offer" "microceph-ceph-nfs" {
  count = var.enable-ceph-nfs ? 1 : 0
  url   = var.ceph-nfs-offer-url
}

data "juju_offer" "microceph-ceph-rgw" {
  count = var.enable-ceph ? 1 : 0
  url   = var.ceph-rgw-offer-url
}

resource "juju_model" "sunbeam" {
  name = var.model

  cloud {
    name   = var.cloud
    region = var.cloud-region
  }

  credential = var.credential
  config     = var.config
}

module "single-mysql" {
  count                 = var.many-mysql ? 0 : 1
  source                = "./modules/mysql"
  model-uuid            = juju_model.sunbeam.uuid
  name                  = local.single-mysql
  channel               = var.mysql-channel
  revision              = var.mysql-revision
  scale                 = var.ha-scale
  resource-configs      = var.mysql-config
  resource-storages     = var.mysql-storage
  base                  = var.mysql-base
  grafana-dashboard-app = local.observability-agent-infra-name
  metrics-endpoint-app  = local.observability-agent-infra-name
  logging-app           = local.observability-agent-infra-name
}

module "many-mysql" {
  for_each              = tomap({ for k, v in local.mysql-services : k => v if v != null })
  source                = "./modules/mysql"
  model-uuid            = juju_model.sunbeam.uuid
  name                  = local.mysql[each.key]
  channel               = var.mysql-channel
  revision              = var.mysql-revision
  scale                 = var.ha-scale
  resource-configs      = merge(var.mysql-config, each.value.configs)
  resource-storages     = merge(var.mysql-storage, each.value.storages)
  base                  = var.mysql-base
  grafana-dashboard-app = local.observability-agent-infra-name
  metrics-endpoint-app  = local.observability-agent-infra-name
  logging-app           = local.observability-agent-infra-name
}

module "rabbitmq" {
  source                = "./modules/rabbitmq"
  model-uuid            = juju_model.sunbeam.uuid
  scale                 = var.ha-scale
  channel               = var.rabbitmq-channel
  revision              = var.rabbitmq-revision
  resource-configs      = var.rabbitmq-config
  resource-storages     = var.rabbitmq-storage
  logging-app           = local.observability-agent-infra-name
  grafana-dashboard-app = local.observability-agent-infra-name
  metrics-endpoint-app  = local.observability-agent-infra-name
}

module "glance" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  source                                = "./modules/openstack-api"
  charm                                 = "glance-k8s"
  name                                  = "glance"
  model-uuid                            = juju_model.sunbeam.uuid
  trust                                 = true
  channel                               = var.glance-channel == null ? var.openstack-channel : var.glance-channel
  revision                              = var.glance-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["glance"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = local.standard-internal-traefik-name
  ingress-public                        = local.standard-public-traefik-name
  scale                                 = var.is-region-controller ? 0 : (var.enable-ceph ? var.os-api-scale : 1)
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.glance-config, {
    ceph-osd-replication-count     = var.ceph-osd-replication-count
    enable-telemetry-notifications = var.enable-telemetry
    region                         = var.region
  })
  resource-storages = var.glance-storage
}

module "keystone" {
  depends_on                         = [module.single-mysql, module.many-mysql]
  source                             = "./modules/openstack-api"
  charm                              = "keystone-k8s"
  name                               = "keystone"
  model-uuid                         = juju_model.sunbeam.uuid
  channel                            = var.keystone-channel == null ? var.openstack-channel : var.keystone-channel
  revision                           = var.keystone-revision
  rabbitmq                           = module.rabbitmq.name
  mysql                              = local.mysql["keystone"]
  ingress-internal                   = local.controller-internal-traefik-name
  ingress-public                     = local.controller-public-traefik-name
  scale                              = var.is-secondary-region ? 0 : var.os-api-scale
  mysql-router-channel               = var.mysql-router-channel
  mysql-router-revision              = var.mysql-router-revision
  base                               = var.base
  mysql-router-base                  = var.mysql-router-base
  logging-app                        = local.observability-agent-name
  mysql-router-logging-app           = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app  = local.observability-agent-infra-name
  resource-configs = merge(var.keystone-config, {
    enable-telemetry-notifications = var.enable-telemetry
    region                         = var.region
    saml-x509-keypair              = var.saml-x509-keypair
  })
  resource-storages = var.keystone-storage
}

module "nova" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  source                                = "./modules/openstack-api"
  charm                                 = "nova-k8s"
  name                                  = "nova"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.nova-channel == null ? var.openstack-channel : var.nova-channel
  revision                              = var.nova-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["nova"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = local.standard-internal-traefik-name
  ingress-public                        = local.standard-public-traefik-name
  scale                                 = var.is-region-controller ? 0 : var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.nova-config, {
    region = var.region
  })
}

resource "juju_integration" "nova-to-ingress-public" {
  count      = var.is-region-controller ? 0 : 1
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.nova.name
    endpoint = "traefik-route-public"
  }

  application {
    name     = juju_application.traefik-public.name
    endpoint = "traefik-route"
  }
}

resource "juju_integration" "nova-to-ingress-internal" {
  count      = var.is-region-controller ? 0 : 1
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.nova.name
    endpoint = "traefik-route-internal"
  }

  application {
    name     = juju_application.traefik.name
    endpoint = "traefik-route"
  }
}

resource "juju_integration" "nova-to-ingress-metadata" {
  count      = var.is-region-controller ? 0 : 1
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.nova.name
    endpoint = "ingress-metadata"
  }

  application {
    name     = juju_application.traefik.name
    endpoint = "ingress"
  }
}

module "horizon" {
  depends_on                          = [module.single-mysql, module.many-mysql]
  source                              = "./modules/openstack-api"
  charm                               = "horizon-k8s"
  name                                = "horizon"
  model-uuid                          = juju_model.sunbeam.uuid
  channel                             = var.horizon-channel == null ? var.openstack-channel : var.horizon-channel
  revision                            = var.horizon-revision
  mysql                               = local.mysql["horizon"]
  keystone-credentials                = local.keystone-service-name
  external-keystone-offer-url         = var.external-keystone-offer-url
  keystone-cacerts                    = local.keystone-service-name
  external-cert-distributor-offer-url = var.external-cert-distributor-offer-url
  keystone-endpoints                  = local.keystone-service-name
  ingress-internal                    = local.controller-internal-traefik-name
  ingress-public                      = local.controller-public-traefik-name
  scale                               = var.is-secondary-region ? 0 : var.os-api-scale
  mysql-router-channel                = var.mysql-router-channel
  mysql-router-revision               = var.mysql-router-revision
  base                                = var.base
  mysql-router-base                   = var.mysql-router-base
  logging-app                         = local.observability-agent-name
  mysql-router-logging-app            = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app  = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app   = local.observability-agent-infra-name
  resource-configs = merge(var.horizon-config, {
    plugins = jsonencode(var.horizon-plugins)
  })
}

module "neutron" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  source                                = "./modules/openstack-api"
  charm                                 = "neutron-k8s"
  name                                  = "neutron"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.neutron-channel == null ? var.openstack-channel : var.neutron-channel
  revision                              = var.neutron-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["neutron"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = local.standard-internal-traefik-name
  ingress-public                        = local.standard-public-traefik-name
  scale                                 = var.is-region-controller ? 0 : var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.neutron-config, {
    region = var.region
  })
}

module "placement" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  source                                = "./modules/openstack-api"
  charm                                 = "placement-k8s"
  name                                  = "placement"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.placement-channel == null ? var.openstack-channel : var.placement-channel
  revision                              = var.placement-revision
  mysql                                 = local.mysql["placement"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = local.standard-internal-traefik-name
  ingress-public                        = local.standard-public-traefik-name
  scale                                 = var.is-region-controller ? 0 : var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.placement-config, {
    region = var.region
  })
}

resource "juju_application" "traefik" {
  name       = "traefik"
  trust      = true
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "traefik-k8s"
    channel  = var.traefik-channel
    revision = var.traefik-revision
    base     = var.traefik-base
  }

  config             = merge(var.traefik-config, lookup(var.traefik-config-map, "traefik", {}))
  storage_directives = var.traefik-storage
  units              = var.ingress-scale
}

resource "juju_integration" "traefik-internal-to-metrics-endpoint" {
  count      = var.enable-observability ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik.name
    endpoint = "metrics-endpoint"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "metrics-endpoint"
  }
}

resource "juju_integration" "traefik-internal-to-grafana-dashboard" {
  count      = var.enable-observability ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik.name
    endpoint = "grafana-dashboard"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "grafana-dashboards-consumer"
  }
}

resource "juju_integration" "traefik-internal-to-observability-agent-loki" {
  count      = var.enable-observability ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik.name
    endpoint = "logging"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "receive-loki-logs"
  }
}

resource "juju_application" "traefik-public" {
  name       = "traefik-public"
  trust      = true
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "traefik-k8s"
    channel  = var.traefik-channel
    revision = var.traefik-revision
    base     = var.traefik-base
  }

  config = merge(
    var.traefik-public-config != {} ? var.traefik-public-config : var.traefik-config,
    lookup(var.traefik-config-map, "traefik-public", {})
  )
  storage_directives = var.traefik-storage
  units              = var.ingress-scale
}

resource "juju_integration" "traefik-public-to-metrics-endpoint" {
  count      = var.enable-observability ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik-public.name
    endpoint = "metrics-endpoint"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "metrics-endpoint"
  }
}

resource "juju_integration" "traefik-public-to-grafana-dashboard" {
  count      = var.enable-observability ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik-public.name
    endpoint = "grafana-dashboard"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "grafana-dashboards-consumer"
  }
}

resource "juju_integration" "traefik-public-to-observability-agent-loki" {
  count      = var.enable-observability ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik-public.name
    endpoint = "logging"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "receive-loki-logs"
  }
}

resource "juju_application" "traefik-rgw" {
  count      = var.enable-ceph ? 1 : 0
  name       = "traefik-rgw"
  trust      = true
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "traefik-k8s"
    channel  = var.traefik-channel
    revision = var.traefik-revision
    base     = var.traefik-base
  }

  config = merge(
    var.traefik-rgw-config != {} ? var.traefik-rgw-config : var.traefik-config,
    lookup(var.traefik-config-map, "traefik-rgw", {})
  )
  storage_directives = var.traefik-storage
  units              = var.ingress-scale
}

resource "juju_offer" "ingress-rgw-offer" {
  count            = var.enable-ceph ? 1 : 0
  model_uuid       = juju_model.sunbeam.uuid
  application_name = juju_application.traefik-rgw[count.index].name
  endpoints        = ["traefik-route"]
}

resource "juju_integration" "traefik-rgw-to-metrics-endpoint" {
  count      = (var.enable-ceph && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik-rgw[count.index].name
    endpoint = "metrics-endpoint"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "metrics-endpoint"
  }
}

resource "juju_integration" "traefik-rgw-to-grafana-dashboard" {
  count      = (var.enable-ceph && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik-rgw[count.index].name
    endpoint = "grafana-dashboard"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "grafana-dashboards-consumer"
  }
}

resource "juju_integration" "traefik-rgw-to-observability-agent-loki" {
  count      = (var.enable-ceph && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik-rgw[count.index].name
    endpoint = "logging"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "receive-loki-logs"
  }
}

resource "juju_application" "certificate-authority" {
  name       = "certificate-authority"
  trust      = true
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "self-signed-certificates"
    channel  = var.certificate-authority-channel
    revision = var.certificate-authority-revision
    base     = var.base
  }

  config = merge(var.certificate-authority-config, {
    ca-common-name = "internal-ca"
  })
}

resource "juju_integration" "certificate-authority-to-keystone-cacert" {
  count      = (var.traefik-to-tls-provider == "certificate-authority" && !var.is-secondary-region) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.certificate-authority.name
    endpoint = "send-ca-cert"
  }

  application {
    name     = module.keystone.name
    endpoint = "receive-ca-cert"
  }
}

resource "juju_integration" "ovn-external-to-neutron" {
  count      = var.is-region-controller ? 0 : 1
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-ovsdb-cms-offer-url
    endpoint  = "ovsdb-cms"
  }

  application {
    name     = module.neutron.name
    endpoint = "ovsdb-cms"
  }
}

# juju integrate neutron vault
resource "juju_integration" "neutron-to-ca" {
  model_uuid = juju_model.sunbeam.uuid
  count      = var.is-region-controller ? 0 : 1

  application {
    name     = module.neutron.name
    endpoint = "certificates"
  }

  application {
    name     = juju_application.certificate-authority.name
    endpoint = "certificates"
  }
}

# juju integrate nova placement
resource "juju_integration" "nova-to-placement" {
  model_uuid = juju_model.sunbeam.uuid
  count      = var.is-region-controller ? 0 : 1

  application {
    name     = module.nova.name
    endpoint = "placement"
  }

  application {
    name     = module.placement.name
    endpoint = "placement"
  }
}

# juju integrate glance microceph
# Skipped when external S3 image storage is enabled; Glance then uses the
# glance-s3-integrator backend below instead of internal Ceph.
resource "juju_integration" "glance-to-ceph" {
  count      = var.enable-glance-s3-storage ? 0 : length(data.juju_offer.microceph)
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.glance.name
    endpoint = "ceph"
  }

  application {
    offer_url = data.juju_offer.microceph[count.index].url
  }
}

# juju integrate horizon glance:cors-origin
resource "juju_integration" "horizon-to-glance-cors-origin" {
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.horizon.name
    endpoint = "cors-origin"
  }

  application {
    name     = module.glance.name
    endpoint = "cors-origin"
  }
}

# S3-compatible object storage backend for Glance images.
data "juju_offer" "glance-s3" {
  count               = var.enable-glance-s3-storage && var.glance-s3-integrator-offer-url != null ? 1 : 0
  url                 = var.glance-s3-integrator-offer-url
  offering_controller = var.glance-s3-integrator-offering-controller
}

# juju integrate glance:s3-credentials <s3-integrator>:s3-credentials
resource "juju_integration" "glance-to-s3" {
  count      = var.enable-glance-s3-storage && var.glance-s3-integrator-offer-url != null ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.glance.name
    endpoint = "s3-credentials"
  }

  application {
    offer_url           = data.juju_offer.glance-s3[count.index].url
    offering_controller = var.glance-s3-integrator-offering-controller
  }
}

module "cinder" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  source                                = "./modules/openstack-api"
  charm                                 = "cinder-k8s"
  name                                  = "cinder"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.cinder-channel == null ? var.openstack-channel : var.cinder-channel
  revision                              = var.cinder-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["cinder"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = local.standard-internal-traefik-name
  ingress-public                        = local.standard-public-traefik-name
  scale                                 = var.is-region-controller ? 0 : var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.cinder-config, {
    enable-telemetry-notifications = var.enable-telemetry
    region                         = var.region
  })
}

# Cinder-volume MySQL router
resource "juju_application" "cinder-volume-mysql-router" {
  count      = var.enable-cinder-volume ? 1 : 0
  name       = "cinder-volume-mysql-router"
  trust      = true
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "mysql-router-k8s"
    channel  = var.mysql-router-channel
    revision = var.mysql-router-revision
    base     = var.mysql-router-base
  }

  units = var.ha-scale
  config = {
    "expose-external" = "loadbalancer"
  }
}

resource "juju_integration" "cinder-volume-mysql-router-to-mysql" {
  count      = length(juju_application.cinder-volume-mysql-router)
  depends_on = [module.single-mysql, module.many-mysql]
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.cinder-volume-mysql-router[count.index].name
    endpoint = "backend-database"
  }

  application {
    name     = local.mysql["cinder"]
    endpoint = "database"
  }
}

resource "juju_offer" "cinder-volume-database-offer" {
  count            = var.enable-cinder-volume ? 1 : 0
  model_uuid       = juju_model.sunbeam.uuid
  application_name = juju_application.cinder-volume-mysql-router[count.index].name
  endpoints        = ["database"]
}

resource "juju_integration" "cinder-volume-mysql-router-to-logging" {
  count      = (var.enable-cinder-volume && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.cinder-volume-mysql-router[count.index].name
    endpoint = "logging"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "receive-loki-logs"
  }
}

resource "juju_integration" "cinder-volume-mysql-router-to-metrics-endpoint" {
  count      = (var.enable-cinder-volume && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.cinder-volume-mysql-router[count.index].name
    endpoint = "metrics-endpoint"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "metrics-endpoint"
  }
}

resource "juju_integration" "cinder-volume-mysql-router-to-grafana-dashboard" {
  count      = (var.enable-cinder-volume && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.cinder-volume-mysql-router[count.index].name
    endpoint = "grafana-dashboard"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "grafana-dashboards-consumer"
  }
}

locals {
  # Fallback on single URL to support backward compatibility
  # Should be removed when 2026.1 hits.
  cinder_volume_offer_urls = var.enable-cinder-volume ? (length(var.cinder-volume-offer-urls) > 0 ? var.cinder-volume-offer-urls : [var.cinder-volume-offer-url]) : []
}

resource "juju_integration" "cinder-to-cinder-volume" {
  # Using count for backward compatibility
  count      = length(local.cinder_volume_offer_urls)
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.cinder.name
    endpoint = "storage-backend"
  }

  application {
    offer_url = local.cinder_volume_offer_urls[count.index]
  }
}

resource "juju_offer" "ca-offer" {
  model_uuid       = juju_model.sunbeam.uuid
  application_name = juju_application.certificate-authority.name
  endpoints        = ["certificates"]
}

module "heat" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-heat ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "heat-k8s"
  name                                  = "heat"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.heat-channel == null ? var.openstack-channel : var.heat-channel
  revision                              = var.heat-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["heat"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-ops                          = local.keystone-service-name
  external-keystone-ops-offer-url       = var.external-keystone-ops-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = ""
  ingress-public                        = ""
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.heat-config, {
    region = var.region
  })
}

resource "juju_integration" "heat-to-ingress-public" {
  count      = var.enable-heat ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.heat[count.index].name
    endpoint = "traefik-route-public"
  }

  application {
    name     = juju_application.traefik-public.name
    endpoint = "traefik-route"
  }
}

resource "juju_integration" "heat-to-ingress-internal" {
  count      = var.enable-heat ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.heat[count.index].name
    endpoint = "traefik-route-internal"
  }

  application {
    name     = juju_application.traefik.name
    endpoint = "traefik-route"
  }
}

module "aodh" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-telemetry ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "aodh-k8s"
  name                                  = "aodh"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.aodh-channel == null ? var.openstack-channel : var.aodh-channel
  revision                              = var.aodh-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["aodh"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.aodh-config, {
    region = var.region
  })
}

module "gnocchi" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-telemetry ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "gnocchi-k8s"
  name                                  = "gnocchi"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.gnocchi-channel == null ? var.openstack-channel : var.gnocchi-channel
  revision                              = var.gnocchi-revision
  mysql                                 = local.mysql["gnocchi"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.gnocchi-config, {
    ceph-osd-replication-count = var.ceph-osd-replication-count
    region                     = var.region
  })
}

# juju integrate gnocchi microceph
# Skipped when external S3 metrics storage is enabled; Gnocchi then uses the
# s3-integrator backend below instead of internal Ceph.
resource "juju_integration" "gnocchi-to-ceph" {
  count      = var.enable-telemetry && !var.enable-telemetry-s3-storage ? length(data.juju_offer.microceph) : 0
  model_uuid = juju_model.sunbeam.uuid
  application {
    name     = module.gnocchi[count.index].name
    endpoint = "ceph"
  }
  application {
    offer_url = data.juju_offer.microceph[count.index].url
  }
}

# S3-compatible object storage backend for Gnocchi metrics.
data "juju_offer" "gnocchi-s3" {
  count               = var.enable-telemetry && var.enable-telemetry-s3-storage && var.telemetry-s3-integrator-offer-url != null ? 1 : 0
  url                 = var.telemetry-s3-integrator-offer-url
  offering_controller = var.telemetry-s3-integrator-offering-controller
}

# juju integrate gnocchi:s3-credentials <s3-integrator>:s3-credentials
resource "juju_integration" "gnocchi-to-s3" {
  count      = var.enable-telemetry && var.enable-telemetry-s3-storage && var.telemetry-s3-integrator-offer-url != null ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.gnocchi[count.index].name
    endpoint = "s3-credentials"
  }

  application {
    offer_url           = data.juju_offer.gnocchi-s3[count.index].url
    offering_controller = var.telemetry-s3-integrator-offering-controller
  }
}

resource "juju_application" "ceilometer" {
  count      = var.enable-telemetry ? 1 : 0
  name       = "ceilometer"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "ceilometer-k8s"
    channel  = var.ceilometer-channel == null ? var.openstack-channel : var.ceilometer-channel
    revision = var.ceilometer-revision
    base     = var.base
  }

  config = merge(var.ceilometer-config, { region = var.region })
  units  = var.ha-scale
}

resource "juju_integration" "ceilometer-to-rabbitmq" {
  count      = var.enable-telemetry ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.ceilometer[count.index].name
    endpoint = "amqp"
  }

  application {
    name     = module.rabbitmq.name
    endpoint = "amqp"
  }
}

resource "juju_integration" "ceilometer-to-keystone" {
  count      = var.enable-telemetry && !var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.keystone.name
    endpoint = "identity-credentials"
  }

  application {
    name     = juju_application.ceilometer[count.index].name
    endpoint = "identity-credentials"
  }
}

resource "juju_integration" "ceilometer-to-keystone-external" {
  count      = var.enable-telemetry && var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-keystone-offer-url
    endpoint  = "identity-credentials"
  }

  application {
    name     = juju_application.ceilometer[count.index].name
    endpoint = "identity-credentials"
  }
}

resource "juju_integration" "ceilometer-to-keystone-cacert" {
  count      = var.enable-telemetry && !var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.keystone.name
    endpoint = "send-ca-cert"
  }

  application {
    name     = juju_application.ceilometer[count.index].name
    endpoint = "receive-ca-cert"
  }
}

resource "juju_integration" "ceilometer-to-keystone-cacert-external" {
  count      = var.enable-telemetry && var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-cert-distributor-offer-url
    endpoint  = "send-ca-cert"
  }

  application {
    name     = juju_application.ceilometer[count.index].name
    endpoint = "receive-ca-cert"
  }
}


resource "juju_integration" "ceilometer-to-gnocchi" {
  count      = var.enable-telemetry ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.gnocchi[count.index].name
    endpoint = "gnocchi-service"
  }

  application {
    name     = juju_application.ceilometer[count.index].name
    endpoint = "gnocchi-db"
  }
}

resource "juju_integration" "ceilometer-to-logging" {
  count      = (local.observability-agent-name != null && length(juju_application.ceilometer) > 0) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.ceilometer[count.index].name
    endpoint = "logging"
  }

  application {
    name     = local.observability-agent-name
    endpoint = "receive-loki-logs"
  }
}

resource "juju_offer" "ceilometer-offer" {
  count            = var.enable-telemetry ? 1 : 0
  model_uuid       = juju_model.sunbeam.uuid
  application_name = juju_application.ceilometer[count.index].name
  endpoints        = ["ceilometer-service"]
}

resource "juju_application" "openstack-exporter" {
  count      = var.enable-telemetry ? 1 : 0
  name       = "openstack-exporter"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "openstack-exporter-k8s"
    channel  = var.openstack-exporter-channel == null ? var.openstack-channel : var.openstack-exporter-channel
    revision = var.openstack-exporter-revision
    base     = var.base
  }

  config = merge(var.openstack-exporter-config, { region = var.region })
  units  = 1
}

resource "juju_integration" "openstack-exporter-to-keystone" {
  count      = var.enable-telemetry && !var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.keystone.name
    endpoint = "identity-ops"
  }

  application {
    name     = juju_application.openstack-exporter[count.index].name
    endpoint = "identity-ops"
  }
}

resource "juju_integration" "openstack-exporter-to-keystone-external" {
  count      = var.enable-telemetry && var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-keystone-ops-offer-url
    endpoint  = "identity-ops"
  }

  application {
    name     = juju_application.openstack-exporter[count.index].name
    endpoint = "identity-ops"
  }
}

resource "juju_integration" "openstack-exporter-to-keystone-cacert" {
  count      = var.enable-telemetry && !var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.keystone.name
    endpoint = "send-ca-cert"
  }

  application {
    name     = juju_application.openstack-exporter[count.index].name
    endpoint = "receive-ca-cert"
  }
}

resource "juju_integration" "openstack-exporter-to-keystone-cacert-external" {
  count      = var.enable-telemetry && var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-cert-distributor-offer-url
    endpoint  = "send-ca-cert"
  }

  application {
    name     = juju_application.openstack-exporter[count.index].name
    endpoint = "receive-ca-cert"
  }
}

resource "juju_integration" "openstack-exporter-to-metrics-endpoint" {
  count      = (var.enable-telemetry && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.openstack-exporter[count.index].name
    endpoint = "metrics-endpoint"
  }

  application {
    name     = juju_application.observability-agent[count.index].name
    endpoint = "metrics-endpoint"
  }
}

resource "juju_integration" "openstack-exporter-to-grafana-dashboard" {
  count      = (var.enable-telemetry && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.openstack-exporter[count.index].name
    endpoint = "grafana-dashboard"
  }

  application {
    name     = juju_application.observability-agent[count.index].name
    endpoint = "grafana-dashboards-consumer"
  }
}

resource "juju_integration" "openstack-exporter-to-logging" {
  count      = (local.observability-agent-name != null && length(juju_application.openstack-exporter) > 0) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.openstack-exporter[count.index].name
    endpoint = "logging"
  }

  application {
    name     = local.observability-agent-name
    endpoint = "receive-loki-logs"
  }
}

module "octavia" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-octavia ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "octavia-k8s"
  name                                  = "octavia"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.octavia-channel == null ? var.openstack-channel : var.octavia-channel
  revision                              = var.octavia-revision
  trust                                 = true
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["octavia"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-ops                          = local.keystone-service-name
  external-keystone-ops-offer-url       = var.external-keystone-ops-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.octavia-config, {
    region = var.region
  })
  resource-storages = var.octavia-storage
}

resource "juju_integration" "ovn-external-to-octavia" {
  count      = var.enable-octavia ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-ovsdb-cms-offer-url
    endpoint  = "ovsdb-cms"
  }

  application {
    name     = module.octavia[count.index].name
    endpoint = "ovsdb-cms"
  }
}


# juju integrate octavia certificates
resource "juju_integration" "octavia-to-ca" {
  count      = var.enable-octavia ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.octavia[count.index].name
    endpoint = "certificates"
  }

  application {
    name     = juju_application.certificate-authority.name
    endpoint = "certificates"
  }
}

# juju integrate octavia barbican
resource "juju_integration" "octavia-to-barbican" {
  count      = (var.enable-octavia && var.enable-barbican) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.octavia[count.index].name
    endpoint = "barbican-service"
  }

  application {
    name     = module.barbican[count.index].name
    endpoint = "barbican-service"
  }
}

# juju integrate octavia manual-tls-certificates amphora_issuing_ca
resource "juju_integration" "octavia-to-ca_amphora_issuing_ca" {
  count      = (var.enable-octavia && var.octavia-to-tls-provider != null) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = var.octavia-to-tls-provider
    endpoint = "certificates"
  }

  application {
    name     = module.octavia[count.index].name
    endpoint = "amphora-issuing-ca"
  }
}

# juju integrate octavia manual-tls-certificates amphora_controller_cert
resource "juju_integration" "octavia-to-ca_amphora_controller_cert" {
  count      = (var.enable-octavia && var.octavia-to-tls-provider != null) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = var.octavia-to-tls-provider
    endpoint = "certificates"
  }

  application {
    name     = module.octavia[count.index].name
    endpoint = "amphora-controller-cert"
  }
}

resource "juju_application" "bind" {
  count      = var.enable-designate ? 1 : 0
  name       = "bind"
  trust      = true
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "designate-bind-k8s"
    channel  = var.bind-channel
    revision = var.bind-revision
    base     = var.base
  }

  config = var.bind-config
  units  = var.ha-scale
}

resource "juju_integration" "bind-to-logging" {
  count      = (local.observability-agent-name != null && length(juju_application.bind) > 0) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.bind[count.index].name
    endpoint = "logging"
  }

  application {
    name     = local.observability-agent-name
    endpoint = "receive-loki-logs"
  }
}

module "designate" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-designate ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "designate-k8s"
  name                                  = "designate"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.designate-channel == null ? var.openstack-channel : var.designate-channel
  revision                              = var.designate-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["designate"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.designate-config, {
    "nameservers" = var.nameservers
    region        = var.region
  })
}

resource "juju_integration" "designate-to-bind" {
  count      = var.enable-designate ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.designate[count.index].name
    endpoint = "dns-backend"
  }

  application {
    name     = juju_application.bind[count.index].name
    endpoint = "dns-backend"
  }
}

resource "juju_integration" "designate-to-neutron" {
  count      = var.enable-designate ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.designate[count.index].name
    endpoint = "dnsaas"
  }

  application {
    name     = module.neutron.name
    endpoint = "external-dns"
  }
}

resource "juju_application" "vault" {
  count      = var.enable-vault ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid
  name       = "vault"
  trust      = true

  charm {
    name     = "vault-k8s"
    channel  = var.vault-channel
    revision = var.vault-revision
    base     = var.base
  }

  config             = var.vault-config
  storage_directives = var.vault-storage
  units              = var.ha-scale
}

resource "juju_integration" "vault-to-logging" {
  count      = (var.enable-vault && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.vault[count.index].name
    endpoint = "logging"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "receive-loki-logs"
  }
}

resource "juju_integration" "vault-to-metrics-endpoint" {
  count      = (var.enable-vault && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.vault[count.index].name
    endpoint = "metrics-endpoint"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "metrics-endpoint"
  }
}

resource "juju_integration" "vault-to-grafana-dashboard" {
  count      = (var.enable-vault && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.vault[count.index].name
    endpoint = "grafana-dashboard"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "grafana-dashboards-consumer"
  }
}

module "barbican" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-barbican ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "barbican-k8s"
  name                                  = "barbican"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.barbican-channel == null ? var.openstack-channel : var.barbican-channel
  revision                              = var.barbican-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["barbican"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-ops                          = local.keystone-service-name
  external-keystone-ops-offer-url       = var.external-keystone-ops-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.barbican-config, {
    region = var.region
  })
}

resource "juju_integration" "barbican-to-vault" {
  count      = (var.enable-barbican && var.enable-vault) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.barbican[count.index].name
    endpoint = "vault-kv"
  }

  application {
    name     = juju_application.vault[count.index].name
    endpoint = "vault-kv"
  }
}

resource "juju_offer" "barbican-offer" {
  count            = var.enable-barbican ? 1 : 0
  model_uuid       = juju_model.sunbeam.uuid
  application_name = module.barbican[count.index].name
  endpoints        = ["barbican-service"]
}

# Ironic feature.
module "ironic" {
  depends_on                         = [module.single-mysql, module.many-mysql]
  count                              = var.enable-ironic ? 1 : 0
  source                             = "./modules/openstack-api"
  charm                              = "ironic-k8s"
  name                               = "ironic"
  model-uuid                         = juju_model.sunbeam.uuid
  channel                            = var.ironic-channel == null ? var.openstack-channel : var.ironic-channel
  revision                           = var.ironic-revision
  rabbitmq                           = module.rabbitmq.name
  mysql                              = local.mysql["ironic"]
  keystone                           = local.keystone-service-name
  keystone-cacerts                   = local.keystone-service-name
  ingress-internal                   = local.standard-internal-traefik-name
  ingress-public                     = local.standard-public-traefik-name
  scale                              = var.is-region-controller ? 0 : var.os-api-scale
  mysql-router-channel               = var.mysql-router-channel
  mysql-router-revision              = var.mysql-router-revision
  base                               = var.base
  mysql-router-base                  = var.mysql-router-base
  logging-app                        = local.observability-agent-name
  mysql-router-logging-app           = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app  = local.observability-agent-infra-name
  resource-configs = merge(var.ironic-config, {
    region = var.region
  })
}

module "nova-ironic" {
  depends_on                         = [module.single-mysql, module.many-mysql]
  count                              = var.enable-ironic ? 1 : 0
  source                             = "./modules/openstack-api"
  charm                              = "nova-ironic-k8s"
  name                               = "nova-ironic"
  model-uuid                         = juju_model.sunbeam.uuid
  channel                            = var.nova-ironic-channel == null ? var.openstack-channel : var.nova-ironic-channel
  revision                           = var.nova-ironic-revision
  rabbitmq                           = module.rabbitmq.name
  mysql                              = local.mysql["nova"]
  keystone-credentials               = local.keystone-service-name
  ingress-internal                   = ""
  ingress-public                     = ""
  scale                              = var.is-region-controller ? 0 : 1
  mysql-router-channel               = var.mysql-router-channel
  mysql-router-revision              = var.mysql-router-revision
  base                               = var.base
  mysql-router-base                  = var.mysql-router-base
  logging-app                        = local.observability-agent-name
  mysql-router-logging-app           = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app  = local.observability-agent-infra-name
  resource-configs = merge(var.nova-ironic-config, {
  })
}

module "ironic-conductor" {
  depends_on                          = [module.single-mysql, module.many-mysql]
  count                               = var.enable-ironic ? 1 : 0
  source                              = "./modules/openstack-api"
  charm                               = "ironic-conductor-k8s"
  name                                = "ironic-conductor"
  model-uuid                          = juju_model.sunbeam.uuid
  trust                               = true
  channel                             = var.ironic-conductor-channel == null ? var.openstack-channel : var.ironic-conductor-channel
  revision                            = var.ironic-conductor-revision
  rabbitmq                            = module.rabbitmq.name
  mysql                               = local.mysql["ironic"]
  keystone-credentials                = local.keystone-service-name
  keystone-cacerts                    = local.keystone-service-name
  external-cert-distributor-offer-url = var.external-cert-distributor-offer-url
  ingress-internal                    = ""
  ingress-public                      = ""
  scale                               = var.is-region-controller ? 0 : var.os-api-scale
  mysql-router-channel                = var.mysql-router-channel
  mysql-router-revision               = var.mysql-router-revision
  base                                = var.base
  mysql-router-base                   = var.mysql-router-base
  logging-app                         = local.observability-agent-name
  mysql-router-logging-app            = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app  = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app   = local.observability-agent-infra-name
  resource-configs = merge(var.ironic-conductor-config, {
  })
}

resource "juju_integration" "ironic-to-ingress-internal" {
  count      = (var.enable-ironic) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.ironic[count.index].name
    endpoint = "traefik-route-internal"
  }

  application {
    name     = juju_application.traefik.name
    endpoint = "traefik-route"
  }
}

resource "juju_integration" "nova-ironic-to-ingress-internal" {
  count      = (var.enable-ironic) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.nova-ironic[count.index].name
    endpoint = "traefik-route-internal"
  }

  application {
    name     = juju_application.traefik.name
    endpoint = "traefik-route"
  }
}

resource "juju_integration" "ironic-to-nova-ironic" {
  count      = (var.enable-ironic) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.ironic[count.index].name
    endpoint = "ironic-api"
  }

  application {
    name     = module.nova-ironic[count.index].name
    endpoint = "ironic-api"
  }
}

resource "juju_integration" "ironic-to-neutron" {
  count      = (var.enable-ironic) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.ironic[count.index].name
    endpoint = "ironic-api"
  }

  application {
    name     = module.neutron.name
    endpoint = "ironic-api"
  }
}

# juju integrate ironic-conductor:ceph-rgw-ready microceph:ceph-rgw-ready
# Skipped when Glance uses external S3 image storage; ironic-conductor then
# pulls images from the same S3 backend instead of Ceph RGW (Swift).
resource "juju_integration" "ironic-conductor-to-ceph-rgw" {
  count      = var.enable-ironic && var.enable-ceph && !var.enable-glance-s3-storage ? length(data.juju_offer.microceph-ceph-rgw) : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.ironic-conductor[count.index].name
    endpoint = "ceph-rgw-ready"
  }

  application {
    offer_url = data.juju_offer.microceph-ceph-rgw[count.index].url
  }
}

# juju integrate ironic-conductor:s3-credentials <s3-integrator>:s3-credentials
resource "juju_integration" "ironic-conductor-to-s3" {
  count      = var.enable-ironic && var.enable-glance-s3-storage && var.glance-s3-integrator-offer-url != null ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.ironic-conductor[count.index].name
    endpoint = "s3-credentials"
  }

  application {
    offer_url           = data.juju_offer.glance-s3[0].url
    offering_controller = var.glance-s3-integrator-offering-controller
  }
}

# juju integrate glance:ceph-rgw-ready microceph:ceph-rgw-ready
resource "juju_integration" "glance-to-ceph-rgw" {
  count      = var.enable-ironic && var.enable-ceph && !var.enable-glance-s3-storage ? length(data.juju_offer.microceph-ceph-rgw) : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.glance.name
    endpoint = "ceph-rgw-ready"
  }

  application {
    offer_url = data.juju_offer.microceph-ceph-rgw[count.index].url
  }
}

module "nova-ironic-shards" {
  for_each                           = var.enable-ironic ? var.ironic-compute-shards : {}
  depends_on                         = [module.single-mysql, module.many-mysql]
  source                             = "./modules/openstack-api"
  charm                              = "nova-ironic-k8s"
  name                               = "nova-ironic-${each.key}"
  model-uuid                         = juju_model.sunbeam.uuid
  channel                            = var.nova-ironic-channel == null ? var.openstack-channel : var.nova-ironic-channel
  revision                           = var.nova-ironic-revision
  rabbitmq                           = module.rabbitmq.name
  mysql                              = local.mysql["nova"]
  keystone-credentials               = local.keystone-service-name
  ingress-internal                   = ""
  ingress-public                     = ""
  scale                              = var.is-region-controller ? 0 : 1
  mysql-router-channel               = var.mysql-router-channel
  mysql-router-revision              = var.mysql-router-revision
  base                               = var.base
  mysql-router-base                  = var.mysql-router-base
  logging-app                        = local.observability-agent-name
  mysql-router-logging-app           = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app  = local.observability-agent-infra-name
  resource-configs = merge(var.nova-ironic-config, {
  })
}

resource "juju_integration" "ironic-to-nova-ironic-shards" {
  for_each   = var.enable-ironic ? var.ironic-compute-shards : {}
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.ironic[0].name
    endpoint = "ironic-api"
  }

  application {
    name     = module.nova-ironic-shards[each.key].name
    endpoint = "ironic-api"
  }
}

resource "juju_integration" "nova-ironic-shards-to-ingress-internal" {
  for_each   = var.enable-ironic ? var.ironic-compute-shards : {}
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.nova-ironic-shards[each.key].name
    endpoint = "traefik-route-internal"
  }

  application {
    name     = juju_application.traefik.name
    endpoint = "traefik-route"
  }
}

module "ironic-conductor-groups" {
  for_each                            = var.enable-ironic ? var.ironic-conductor-groups : {}
  depends_on                          = [module.single-mysql, module.many-mysql]
  source                              = "./modules/openstack-api"
  charm                               = "ironic-conductor-k8s"
  name                                = "ironic-conductor-${each.key}"
  model-uuid                          = juju_model.sunbeam.uuid
  trust                               = true
  channel                             = var.ironic-conductor-channel == null ? var.openstack-channel : var.ironic-conductor-channel
  revision                            = var.ironic-conductor-revision
  rabbitmq                            = module.rabbitmq.name
  mysql                               = local.mysql["ironic"]
  keystone-credentials                = local.keystone-service-name
  keystone-cacerts                    = local.keystone-service-name
  external-cert-distributor-offer-url = var.external-cert-distributor-offer-url
  ingress-internal                    = ""
  ingress-public                      = ""
  scale                               = var.is-region-controller ? 0 : var.os-api-scale
  mysql-router-channel                = var.mysql-router-channel
  mysql-router-revision               = var.mysql-router-revision
  base                                = var.base
  mysql-router-base                   = var.mysql-router-base
  logging-app                         = local.observability-agent-name
  mysql-router-logging-app            = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app  = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app   = local.observability-agent-infra-name
  resource-configs                    = merge(var.ironic-conductor-config, each.value)
}

# juju integrate ironic-conductor-<group>:ceph-rgw-ready microceph:ceph-rgw-ready
# Skipped when Glance uses external S3 image storage; the group conductors then
# pull images from the same S3 backend instead of Ceph RGW (Swift).
resource "juju_integration" "ironic-conductor-groups-to-ceph-rgw" {
  for_each   = var.enable-ironic && !var.enable-glance-s3-storage ? var.ironic-conductor-groups : {}
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.ironic-conductor-groups[each.key].name
    endpoint = "ceph-rgw"
  }

  application {
    offer_url = data.juju_offer.microceph-ceph-rgw[0].url
  }
}

# juju integrate ironic-conductor-<group>:s3-credentials <s3-integrator>:s3-credentials
resource "juju_integration" "ironic-conductor-groups-to-s3" {
  for_each   = var.enable-ironic && var.enable-glance-s3-storage && var.glance-s3-integrator-offer-url != null ? var.ironic-conductor-groups : {}
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.ironic-conductor-groups[each.key].name
    endpoint = "s3-credentials"
  }

  application {
    offer_url           = data.juju_offer.glance-s3[0].url
    offering_controller = var.glance-s3-integrator-offering-controller
  }
}

resource "juju_application" "neutron-baremetal-switch-config" {
  count      = var.enable-ironic ? 1 : 0
  name       = "neutron-baremetal-switch-config"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "neutron-baremetal-switch-config-k8s"
    channel  = var.neutron-baremetal-switch-config-channel == null ? var.openstack-channel : var.neutron-baremetal-switch-config-channel
    revision = var.neutron-baremetal-switch-config-revision
    base     = var.base
  }

  # This is a config charm so 1 unit is enough
  units = var.is-region-controller ? 0 : 1
  config = {
    "conf-secrets" = var.netconf-conf-secrets
  }
}

resource "juju_application" "neutron-generic-switch-config" {
  count      = var.enable-ironic ? 1 : 0
  name       = "neutron-generic-switch-config"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "neutron-generic-switch-config-k8s"
    channel  = var.neutron-generic-switch-config-channel == null ? var.openstack-channel : var.neutron-generic-switch-config-channel
    revision = var.neutron-generic-switch-config-revision
    base     = var.base
  }

  # This is a config charm so 1 unit is enough
  units = var.is-region-controller ? 0 : 1
  config = {
    "conf-secrets" = var.generic-conf-secrets
  }
}

resource "juju_integration" "neutron-to-baremetal-switch-config" {
  count      = (var.enable-ironic && var.netconf-conf-secrets != "") ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.neutron.name
    endpoint = "baremetal-switch-config"
  }

  application {
    name     = juju_application.neutron-baremetal-switch-config[count.index].name
    endpoint = "switch-config"
  }
}

resource "juju_integration" "neutron-to-generic-switch-config" {
  count      = (var.enable-ironic && var.generic-conf-secrets != "") ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.neutron.name
    endpoint = "generic-switch-config"
  }

  application {
    name     = juju_application.neutron-generic-switch-config[count.index].name
    endpoint = "switch-config"
  }
}

module "magnum" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-magnum ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "magnum-k8s"
  name                                  = "magnum"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.magnum-channel == null ? var.openstack-channel : var.magnum-channel
  revision                              = var.magnum-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["magnum"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-ops                          = local.keystone-service-name
  external-keystone-ops-offer-url       = var.external-keystone-ops-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.magnum-config, {
    "cluster-user-trust" = "true"
    region               = var.region
  })
}

module "manila" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-manila ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "manila-k8s"
  name                                  = "manila"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.manila-channel == null ? var.openstack-channel : var.manila-channel
  revision                              = var.manila-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["manila"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.manila-config, {
    region = var.region
  })
}

module "manila-cephfs" {
  depends_on                         = [module.single-mysql, module.many-mysql]
  count                              = var.enable-manila-cephfs ? 1 : 0
  source                             = "./modules/openstack-api"
  charm                              = "manila-cephfs-k8s"
  name                               = "manila-cephfs"
  model-uuid                         = juju_model.sunbeam.uuid
  channel                            = var.manila-cephfs-channel == null ? var.openstack-channel : var.manila-cephfs-channel
  revision                           = var.manila-cephfs-revision
  rabbitmq                           = module.rabbitmq.name
  mysql                              = local.mysql["manila"]
  keystone-credentials               = local.keystone-service-name
  external-keystone-offer-url        = var.external-keystone-offer-url
  ingress-internal                   = ""
  ingress-public                     = ""
  scale                              = var.os-api-scale
  mysql-router-channel               = var.mysql-router-channel
  mysql-router-revision              = var.mysql-router-revision
  base                               = var.base
  mysql-router-base                  = var.mysql-router-base
  logging-app                        = local.observability-agent-name
  mysql-router-logging-app           = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app  = local.observability-agent-infra-name
}

resource "juju_integration" "manila-cephfs-to-manila" {
  count      = (var.enable-manila && var.enable-manila-cephfs) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.manila-cephfs[count.index].name
    endpoint = "manila"
  }

  application {
    name     = module.manila[count.index].name
    endpoint = "manila"
  }
}

# juju integrate manila-cephfs:ceph-nfs microceph:ceph-nfs
resource "juju_integration" "manila-cephfs-to-ceph" {
  count      = var.enable-manila-cephfs ? length(data.juju_offer.microceph-ceph-nfs) : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.manila-cephfs[count.index].name
    endpoint = "ceph-nfs"
  }

  application {
    offer_url = data.juju_offer.microceph-ceph-nfs[count.index].url
  }
}

# manila-data MySQL router
resource "juju_application" "manila-data-mysql-router" {
  count      = var.enable-manila ? 1 : 0
  name       = "manila-data-mysql-router"
  trust      = true
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "mysql-router-k8s"
    channel  = var.mysql-router-channel
    revision = var.mysql-router-revision
    base     = var.mysql-router-base
  }

  units = var.ha-scale
  config = {
    "expose-external" = "loadbalancer"
  }
}

resource "juju_integration" "manila-data-mysql-router-to-mysql" {
  count      = length(juju_application.manila-data-mysql-router)
  depends_on = [module.single-mysql, module.many-mysql]
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.manila-data-mysql-router[count.index].name
    endpoint = "backend-database"
  }

  application {
    name     = local.mysql["manila"]
    endpoint = "database"
  }
}

resource "juju_offer" "manila-data-database-offer" {
  count            = var.enable-manila ? 1 : 0
  model_uuid       = juju_model.sunbeam.uuid
  application_name = juju_application.manila-data-mysql-router[count.index].name
  endpoints        = ["database"]
}

resource "juju_integration" "manila-data-mysql-router-to-logging" {
  count      = (var.enable-manila && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.manila-data-mysql-router[count.index].name
    endpoint = "logging"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "receive-loki-logs"
  }
}

resource "juju_integration" "manila-data-mysql-router-to-metrics-endpoint" {
  count      = (var.enable-manila && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.manila-data-mysql-router[count.index].name
    endpoint = "metrics-endpoint"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "metrics-endpoint"
  }
}

resource "juju_integration" "manila-data-mysql-router-to-grafana-dashboard" {
  count      = (var.enable-manila && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.manila-data-mysql-router[count.index].name
    endpoint = "grafana-dashboard"
  }

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "grafana-dashboards-consumer"
  }
}

resource "juju_application" "ldap-apps" {
  for_each   = var.ldap-apps
  name       = "keystone-ldap-${each.key}"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "keystone-ldap-k8s"
    channel  = var.ldap-channel
    revision = var.ldap-revision
    base     = var.base
  }
  # This is a config charm so 1 unit is enough
  units  = 1
  config = each.value
}

resource "juju_integration" "ldap-apps-to-logging" {
  for_each   = local.observability-agent-name != null ? var.ldap-apps : {}
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.ldap-apps[each.key].name
    endpoint = "logging"
  }

  application {
    name     = local.observability-agent-name
    endpoint = "receive-loki-logs"
  }
}

resource "juju_integration" "ldap-to-keystone" {
  for_each   = var.ldap-apps
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = "keystone-ldap-${each.key}"
    endpoint = "domain-config"
  }

  application {
    name     = module.keystone.name
    endpoint = "domain-config"
  }
}

resource "juju_application" "manual-tls-certificates" {
  count      = (var.traefik-to-tls-provider == "manual-tls-certificates" || var.traefik-to-tls-provider == "vault" || var.octavia-to-tls-provider == "manual-tls-certificates") ? 1 : 0
  name       = "manual-tls-certificates"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "manual-tls-certificates"
    channel  = var.manual-tls-certificates-channel
    revision = var.manual-tls-certificates-revision
    base     = var.base
  }

  units  = 1 # does not scale
  config = var.manual-tls-certificates-config
}

resource "juju_integration" "manual-tls-certificates-to-vault" {
  count      = var.traefik-to-tls-provider == "vault" ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = "manual-tls-certificates"
    endpoint = "certificates"
  }

  application {
    name     = var.traefik-to-tls-provider
    endpoint = "tls-certificates-pki"
  }
}

resource "juju_integration" "traefik-public-to-tls-provider" {
  count      = var.enable-tls-for-public-endpoint ? (var.traefik-to-tls-provider == null ? 0 : 1) : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik-public.name
    endpoint = "certificates"
  }

  application {
    name     = var.traefik-to-tls-provider
    endpoint = var.traefik-to-tls-provider == "vault" ? "vault-pki" : "certificates"
  }
}

resource "juju_integration" "traefik-to-tls-provider" {
  count      = var.enable-tls-for-internal-endpoint ? (var.traefik-to-tls-provider == null ? 0 : 1) : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik.name
    endpoint = "certificates"
  }

  application {
    name     = var.traefik-to-tls-provider
    endpoint = var.traefik-to-tls-provider == "vault" ? "vault-pki" : "certificates"
  }
}

resource "juju_integration" "traefik-rgw-to-tls-provider" {
  count      = (var.enable-ceph && var.enable-tls-for-rgw-endpoint) ? (var.traefik-to-tls-provider == null ? 0 : 1) : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik-rgw[count.index].name
    endpoint = "certificates"
  }

  application {
    name     = var.traefik-to-tls-provider
    endpoint = var.traefik-to-tls-provider == "vault" ? "vault-pki" : "certificates"
  }
}

resource "juju_application" "tempest" {
  count      = var.enable-validation ? 1 : 0
  name       = "tempest"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "tempest-k8s"
    channel  = var.tempest-channel == null ? var.openstack-channel : var.tempest-channel
    revision = var.tempest-revision
    base     = var.base
  }

  units  = 1
  config = merge(var.tempest-config, { region = var.region })
}

resource "juju_integration" "tempest-to-keystone" {
  count      = var.enable-validation && !var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.keystone.name
    endpoint = "identity-ops"
  }

  application {
    name     = juju_application.tempest[count.index].name
    endpoint = "identity-ops"
  }
}

resource "juju_integration" "tempest-to-keystone-external" {
  count      = var.enable-validation && var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-keystone-ops-offer-url
    endpoint  = "identity-ops"
  }

  application {
    name     = juju_application.tempest[count.index].name
    endpoint = "identity-ops"
  }
}

resource "juju_integration" "tempest-to-keystone-cacert" {
  count      = var.enable-validation && !var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.keystone.name
    endpoint = "send-ca-cert"
  }

  application {
    name     = juju_application.tempest[count.index].name
    endpoint = "receive-ca-cert"
  }
}


resource "juju_integration" "tempest-to-keystone-cacert-external" {
  count      = var.enable-validation && var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-cert-distributor-offer-url
    endpoint  = "send-ca-cert"
  }

  application {
    name     = juju_application.tempest[count.index].name
    endpoint = "receive-ca-cert"
  }
}

resource "juju_integration" "tempest-to-observability-agent-loki" {
  count      = (var.enable-validation && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.tempest[count.index].name
    endpoint = "logging"
  }

  application {
    name     = juju_application.observability-agent[count.index].name
    endpoint = "receive-loki-logs"
  }
}

resource "juju_integration" "tempest-to-observability-agent-grafana" {
  count      = (var.enable-validation && var.enable-observability) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.tempest[count.index].name
    endpoint = "grafana-dashboard"
  }

  application {
    name     = juju_application.observability-agent[count.index].name
    endpoint = "grafana-dashboards-consumer"
  }
}

resource "juju_application" "observability-agent" {
  count      = var.enable-observability ? 1 : 0
  name       = "opentelemetry-collector"
  model_uuid = juju_model.sunbeam.uuid
  trust      = true


  charm {
    name     = "opentelemetry-collector-k8s"
    base     = var.base
    channel  = var.opentelemetry-collector-channel
    revision = var.opentelemetry-collector-revision
  }

  units  = var.ha-scale
  config = var.opentelemetry-collector-config
  storage_directives = merge(
    var.opentelemetry-collector-storage, lookup(var.opentelemetry-collector-storage-map, "opentelemetry-collector", {})
  )
}

resource "juju_integration" "observability-agent-to-receive-remote-write" {
  count      = (var.enable-observability && var.receive-remote-write-offer-url != null) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.observability-agent[count.index].name
    endpoint = "send-remote-write"
  }

  application {
    offer_url = var.receive-remote-write-offer-url
    endpoint  = "receive-remote-write"
  }
}

resource "juju_integration" "observability-agent-to-logging" {
  count      = (var.enable-observability && var.logging-offer-url != null) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.observability-agent[count.index].name
    endpoint = "send-loki-logs"
  }

  application {
    offer_url = var.logging-offer-url
  }
}

resource "juju_integration" "observability-agent-to-cos-grafana" {
  count      = (var.enable-observability && var.grafana-dashboard-offer-url != null) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.observability-agent[count.index].name
    endpoint = "grafana-dashboards-provider"
  }

  application {
    offer_url = var.grafana-dashboard-offer-url
  }
}

# Separate collector for infrastructure-level charms (e.g. mysql, mysql-router, rabbitmq, vault) that expose COS endpoints.
resource "juju_application" "observability-agent-infra" {
  count      = var.enable-observability ? 1 : 0
  name       = "opentelemetry-collector-infra"
  model_uuid = juju_model.sunbeam.uuid
  trust      = true

  charm {
    name     = "opentelemetry-collector-k8s"
    base     = var.base
    channel  = var.opentelemetry-collector-channel
    revision = var.opentelemetry-collector-revision
  }

  units  = var.ha-scale
  config = var.opentelemetry-collector-config
  storage_directives = merge(
    var.opentelemetry-collector-storage, lookup(var.opentelemetry-collector-storage-map, "opentelemetry-collector-infra", {})
  )
}

resource "juju_integration" "observability-agent-infra-to-receive-remote-write" {
  count      = (var.enable-observability && var.receive-remote-write-offer-url != null) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "send-remote-write"
  }

  application {
    offer_url = var.receive-remote-write-offer-url
    endpoint  = "receive-remote-write"
  }
}

resource "juju_integration" "observability-agent-infra-to-logging" {
  count      = (var.enable-observability && var.logging-offer-url != null) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "send-loki-logs"
  }

  application {
    offer_url = var.logging-offer-url
  }
}

resource "juju_integration" "observability-agent-infra-to-cos-grafana" {
  count      = (var.enable-observability && var.grafana-dashboard-offer-url != null) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.observability-agent-infra[count.index].name
    endpoint = "grafana-dashboards-provider"
  }

  application {
    offer_url = var.grafana-dashboard-offer-url
  }
}

resource "juju_application" "images-sync" {
  count      = var.enable-images-sync ? 1 : 0
  name       = "images-sync"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "openstack-images-sync-k8s"
    channel  = var.images-sync-channel == null ? var.openstack-channel : var.images-sync-channel
    revision = var.images-sync-revision
    base     = var.base
  }

  units  = 1
  config = merge(var.images-sync-config, { region = var.region })
}

resource "juju_integration" "images-sync-to-keystone" {
  count      = var.enable-images-sync && !var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.keystone.name
    endpoint = "identity-service"
  }

  application {
    name     = juju_application.images-sync[count.index].name
    endpoint = "identity-service"
  }
}

resource "juju_integration" "images-sync-to-keystone-external" {
  count      = var.enable-images-sync && var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-keystone-endpoints-offer-url
    endpoint  = "identity-service"
  }

  application {
    name     = juju_application.images-sync[count.index].name
    endpoint = "identity-service"
  }
}

resource "juju_integration" "images-sync-to-traefik-internal" {
  count      = var.enable-images-sync ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik.name
    endpoint = "ingress"
  }

  application {
    name     = juju_application.images-sync[count.index].name
    endpoint = "ingress-internal"
  }
}

resource "juju_integration" "images-sync-to-traefik-public" {
  count      = var.enable-images-sync ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.traefik-public.name
    endpoint = "ingress"
  }

  application {
    name     = juju_application.images-sync[count.index].name
    endpoint = "ingress-public"
  }
}

resource "juju_integration" "images-sync-to-keystone-cacert" {
  count      = var.enable-images-sync && !var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.keystone.name
    endpoint = "send-ca-cert"
  }

  application {
    name     = juju_application.images-sync[count.index].name
    endpoint = "receive-ca-cert"
  }
}

resource "juju_integration" "images-sync-to-keystone-cacert-external" {
  count      = var.enable-images-sync && var.is-secondary-region ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    offer_url = var.external-cert-distributor-offer-url
    endpoint  = "send-ca-cert"
  }

  application {
    name     = juju_application.images-sync[count.index].name
    endpoint = "receive-ca-cert"
  }
}

resource "juju_integration" "images-sync-to-logging" {
  count      = (local.observability-agent-name != null && length(juju_application.images-sync) > 0) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = juju_application.images-sync[count.index].name
    endpoint = "logging"
  }

  application {
    name     = local.observability-agent-name
    endpoint = "receive-loki-logs"
  }
}

module "watcher" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-watcher ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "watcher-k8s"
  name                                  = "watcher"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.watcher-channel == null ? var.openstack-channel : var.watcher-channel
  revision                              = var.watcher-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["watcher"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.watcher-config, {
    enable-telemetry-notifications = var.enable-telemetry
    region                         = var.region
  })
}

resource "juju_integration" "watcher-to-gnocchi" {
  count      = (var.enable-watcher && var.enable-telemetry) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.gnocchi[count.index].name
    endpoint = "gnocchi-service"
  }

  application {
    name     = module.watcher[count.index].name
    endpoint = "gnocchi-db"
  }
}

module "consul-management" {
  count             = var.enable-consul-management ? 1 : 0
  source            = "./modules/consul"
  model-uuid        = juju_model.sunbeam.uuid
  name              = "consul-management"
  scale             = var.ha-scale
  channel           = var.consul-channel
  revision          = var.consul-revision
  resource-configs  = merge(var.consul-config, lookup(var.consul-config-map, "consul-management", {}))
  resource-storages = var.consul-storage
}

module "consul-tenant" {
  count             = var.enable-consul-tenant ? 1 : 0
  source            = "./modules/consul"
  model-uuid        = juju_model.sunbeam.uuid
  name              = "consul-tenant"
  scale             = var.ha-scale
  channel           = var.consul-channel
  revision          = var.consul-revision
  resource-configs  = merge(var.consul-config, lookup(var.consul-config-map, "consul-tenant", {}))
  resource-storages = var.consul-storage
}

module "consul-storage" {
  count             = var.enable-consul-storage ? 1 : 0
  source            = "./modules/consul"
  model-uuid        = juju_model.sunbeam.uuid
  name              = "consul-storage"
  scale             = var.ha-scale
  channel           = var.consul-channel
  revision          = var.consul-revision
  resource-configs  = merge(var.consul-config, lookup(var.consul-config-map, "consul-storage", {}))
  resource-storages = var.consul-storage
}

module "masakari" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-masakari ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "masakari-k8s"
  name                                  = "masakari"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.masakari-channel == null ? var.openstack-channel : var.masakari-channel
  revision                              = var.masakari-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["masakari"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.masakari-config, {
    region = var.region
  })
}

resource "juju_integration" "masakari-to-consul-management" {
  count      = (var.enable-masakari && var.enable-consul-management) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.masakari[count.index].name
    endpoint = "consul-management"
  }

  application {
    name     = module.consul-management[count.index].name
    endpoint = "consul-cluster"
  }
}

resource "juju_integration" "masakari-to-consul-tenant" {
  count      = (var.enable-masakari && var.enable-consul-tenant) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.masakari[count.index].name
    endpoint = "consul-tenant"
  }

  application {
    name     = module.consul-tenant[count.index].name
    endpoint = "consul-cluster"
  }
}

resource "juju_integration" "masakari-to-consul-storage" {
  count      = (var.enable-masakari && var.enable-consul-storage) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.masakari[count.index].name
    endpoint = "consul-storage"
  }

  application {
    name     = module.consul-storage[count.index].name
    endpoint = "consul-cluster"
  }
}

resource "juju_offer" "masakari-offer" {
  count            = var.enable-masakari ? 1 : 0
  model_uuid       = juju_model.sunbeam.uuid
  application_name = module.masakari[count.index].name
  endpoints        = ["masakari-service"]
}

module "cloudkitty" {
  depends_on                            = [module.single-mysql, module.many-mysql]
  count                                 = var.enable-cloudkitty ? 1 : 0
  source                                = "./modules/openstack-api"
  charm                                 = "cloudkitty-k8s"
  name                                  = "cloudkitty"
  model-uuid                            = juju_model.sunbeam.uuid
  channel                               = var.cloudkitty-channel == null ? var.openstack-channel : var.cloudkitty-channel
  revision                              = var.cloudkitty-revision
  rabbitmq                              = module.rabbitmq.name
  mysql                                 = local.mysql["cloudkitty"]
  keystone                              = local.keystone-service-name
  external-keystone-endpoints-offer-url = var.external-keystone-endpoints-offer-url
  keystone-cacerts                      = local.keystone-service-name
  external-cert-distributor-offer-url   = var.external-cert-distributor-offer-url
  ingress-internal                      = juju_application.traefik.name
  ingress-public                        = juju_application.traefik-public.name
  scale                                 = var.os-api-scale
  mysql-router-channel                  = var.mysql-router-channel
  mysql-router-revision                 = var.mysql-router-revision
  base                                  = var.base
  mysql-router-base                     = var.mysql-router-base
  logging-app                           = local.observability-agent-name
  mysql-router-logging-app              = local.observability-agent-infra-name
  mysql-router-grafana-dashboard-app    = local.observability-agent-infra-name
  mysql-router-metrics-endpoint-app     = local.observability-agent-infra-name
  resource-configs = merge(var.cloudkitty-config, {
    region = var.region
  })
}

resource "juju_integration" "cloudkitty-to-gnocchi" {
  count      = (var.enable-cloudkitty && var.enable-telemetry) ? 1 : 0
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.gnocchi[count.index].name
    endpoint = "gnocchi-service"
  }

  application {
    name     = module.cloudkitty[count.index].name
    endpoint = "gnocchi-db"
  }
}

resource "juju_integration" "keystone-to-trusted-dashboard-endpoint" {
  count      = var.is-secondary-region ? 0 : 1
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = module.keystone.name
    endpoint = "trusted-dashboard"
  }

  application {
    name     = module.horizon.name
    endpoint = "trusted-dashboard"
  }
}

resource "juju_application" "sso-openid-providers" {
  for_each   = var.sso-providers.openid
  name       = "keystone-idp-openid-${each.key}"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "kratos-external-idp-integrator"
    channel  = var.kratos-idp-channel
    revision = var.kratos-idp-revision
    base     = var.kratos-idp-base
  }
  units  = 1
  config = each.value
}

resource "juju_integration" "sso-openid-to-keystone" {
  for_each   = var.sso-providers.openid
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = "keystone-idp-openid-${each.key}"
    endpoint = "kratos-external-idp"
  }

  application {
    name     = module.keystone.name
    endpoint = "external-idp"
  }
}

resource "juju_application" "sso-saml2-providers" {
  for_each   = var.sso-providers.saml2
  name       = "keystone-idp-saml2-${each.key}"
  model_uuid = juju_model.sunbeam.uuid

  charm {
    name     = "keystone-saml-k8s"
    channel  = var.keystone-saml-channel == null ? var.openstack-channel : var.keystone-saml-channel
    revision = var.keystone-saml-revision
    base     = var.base
  }
  units  = 1
  config = each.value
}

resource "juju_integration" "sso-saml2-to-keystone" {
  for_each   = var.sso-providers.saml2
  model_uuid = juju_model.sunbeam.uuid

  application {
    name     = "keystone-idp-saml2-${each.key}"
    endpoint = "keystone-saml"
  }

  application {
    name     = module.keystone.name
    endpoint = "keystone-saml"
  }
}
