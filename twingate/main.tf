## Terraform Configuration
terraform {
  required_providers {
    twingate = {
      source = "Twingate/twingate"
    }
  }
}

## Provider Configuration
provider "twingate" {
  api_token = var.twingate_api_token
  network   = var.twingate_network
}

## Resource Creation
resource "twingate_remote_network" "homelab_network" {
  name = "homelab"
}

# Every *.dmitriyr.com name goes through Nginx Proxy Manager. The connector resolves
# it with Pi-hole, so remote clients reach the same services as on the LAN.
resource "twingate_resource" "dmitriyr_services" {
  name              = "dmitriyr.com services"
  address           = "*.dmitriyr.com"
  remote_network_id = twingate_remote_network.homelab_network.id
}

resource "twingate_resource" "homelab_servers" {
  name              = "homelab servers VLAN"
  address           = "192.168.30.0/24"
  remote_network_id = twingate_remote_network.homelab_network.id
}

resource "twingate_connector" "homelab_network" {
  remote_network_id = twingate_remote_network.homelab_network.id
  name              = "homelab-connector"
}
