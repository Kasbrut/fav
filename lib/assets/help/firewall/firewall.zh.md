# 防火墙与端口开放

## 需要检查哪些规则

服务商的防火墙与服务器本机的防火墙可以同时生效。即使 FAV 已通过 SSH 成功安装 WireGuard，防火墙仍可能拦截 WireGuard 的入站流量。

## 如何允许连接

在服务商控制台中找到这台服务器的防火墙或安全组。检查入站规则，协议选择 **UDP**，端口填写服务器上配置的 WireGuard 端口（默认为 **51820**）。只放行 TCP 无法连接 WireGuard。

尽量将来源限制为设备使用的地址。手机切换网络时，公网地址可能会变化。请确认规则已应用到正确的服务器和 IP 版本。

FAV 会为 VPN 配置数据包转发和 NAT。如果服务器启用了 UFW 或其他防火墙，还需要在其中放行同一 UDP 端口。请保留 SSH 访问规则，然后在 FAV 中重新检查端口。

## 服务商文档

- [IONOS](https://www.ionos.com/help/server-cloud-infrastructure/firewall-policies/editing-a-firewall-policy/)
- [Hetzner Cloud](https://docs.hetzner.com/cloud/firewalls/overview)
- [OVHcloud](https://help.ovhcloud.com)
- [Aruba Cloud](https://kb.arubacloud.com)
- [DigitalOcean](https://docs.digitalocean.com/products/networking/firewalls/)
- [AWS Lightsail](https://docs.aws.amazon.com/lightsail/latest/userguide/amazon-lightsail-editing-firewall-rules.html)
- [Google Cloud](https://cloud.google.com/firewall/docs/firewalls)
- [Oracle Cloud](https://docs.oracle.com/iaas/Content/Network/Concepts/securityrules.htm)
