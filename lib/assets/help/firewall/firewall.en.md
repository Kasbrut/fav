# Firewall and port opening

## Where do I allow traffic?

Your provider may filter connections before they reach the server. The server may also run a firewall such as UFW. Check both. FAV sets up forwarding and NAT for the VPN. You need to allow incoming connections through the firewalls.

## Which rule do I need?

In your provider’s dashboard, look for network rules or *security groups*. Select your server and allow **inbound UDP** on **port 51820** or the port you chose in FAV. Check the same rule on the server if its firewall is active.

Limit the source to the networks you use if you know them. Your IP address may change when you switch from Wi-Fi to mobile data. Check that the rule covers the new network and, if you connect to an IPv6 address, IPv6 sources.

Keep SSH available from your network on its configured TCP port. Leave the firewall enabled while testing the VPN.

## Provider instructions

- [IONOS](https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/)
- [Hetzner Cloud](https://docs.hetzner.com/cloud/firewalls/overview)
- [OVHcloud](https://help.ovhcloud.com)
- [Aruba Cloud](https://kb.arubacloud.com)
- [DigitalOcean](https://docs.digitalocean.com/products/networking/firewalls/)
- [AWS Lightsail](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html)
- [Google Cloud](https://cloud.google.com/firewall/docs/firewalls)
- [Oracle Cloud](https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm)
