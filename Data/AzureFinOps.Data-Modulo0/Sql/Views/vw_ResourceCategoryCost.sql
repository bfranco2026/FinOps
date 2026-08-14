-- View: cost.vw_ResourceCategoryCost
-- Centralized classification for Module 4 resource dashboards.
-- Maps raw FOCUS cost rows into business-friendly resource categories,
-- network/app subcategories, and cost nature buckets.
--
-- Classification priority order:
--   1. Azure portal display names (how ResourceType is stored in FOCUS CSV exports)
--   2. ARM resource type paths (forward-compatibility for future FOCUS versions)
--   3. ServiceCategory / ServiceName fallbacks
--
-- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
EXEC(N'
CREATE OR ALTER VIEW cost.vw_ResourceCategoryCost AS
SELECT
    cf.CostFactId,
    cf.ChargePeriodStart,
    cf.ChargePeriodEnd,
    cf.BillingPeriod,
    cf.SubscriptionId,
    cf.SubscriptionName,
    cf.BillingCurrency,
    cf.ResourceGroup,
    cf.ResourceId,
    cf.ResourceName,
    cf.ResourceType,
    cf.ServiceCategory,
    cf.ServiceName,
    cf.ChargeDescription,
    cf.BilledCost,
    cf.EffectiveCost,
    cf.Tag_Application,
    cf.Tag_CostCenter,
    cf.Tag_Environment,
    cf.Tag_Owner,
    CASE
        -- Display names (primary: Azure FOCUS CSV exports store portal display name in ResourceType)
        WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
        WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
        WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
        WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
        WHEN norm.ResourceTypeNormalized IN (''capacity reservation'', ''image'', ''vm image version'') THEN ''VirtualMachine''
        WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
        -- ARM paths (fallback for future FOCUS spec versions)
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''VirtualMachine''
        WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''VirtualMachine''
        WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SqlServer''
        WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SqlServer''
        WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
        WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
        ELSE ''Other''
    END AS CategoryCode,
    CASE
        -- Display names (primary)
        WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machines''
        WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
        WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SQL servers''
        WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL servers''
        WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
        WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
        WHEN norm.ResourceTypeNormalized IN (''capacity reservation'', ''image'', ''vm image version'') THEN ''Virtual machines''
        WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
        WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
        -- ARM paths (fallback)
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machines''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL servers''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SQL servers''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL servers''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
        -- ServiceCategory / ServiceName fallbacks
        WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''Virtual machines''
        WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''Virtual machines''
        WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SQL servers''
        WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SQL servers''
        WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
        WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
        ELSE ''Other''
    END AS CategoryLabel,
    CASE
        -- Display names (primary)
        WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
        WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''DeploymentSlot''
        WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''AppServicePlan''
        WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''WebApp''
        WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''WebApp''
        WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''WebApp''
        WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SqlDatabase''
        WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''ManagedInstance''
        WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''RecoveryServicesVault''
        WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''BackupVault''
        WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''RestorePointCollection''
        WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''ManagedDisk''
        WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''StorageAccount''
        WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
        WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''CapacityReservation''
        WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image version'') THEN ''VirtualMachineImage''
        WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
        WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''PrivateEndpoint''
        WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''PublicIpAddress''
        WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''PrivateDnsZone''
        WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''PublicIpPrefix''
        WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''NetworkWatcher''
        WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''VirtualNetwork''
        WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''LoadBalancer''
        WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''ApplicationGateway''
        WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''NetworkInterface''
        WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''NetworkSecurityGroup''
        WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NatGateway''
        WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VpnGateway''
        WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRouteCircuit''
        WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''TrafficManagerProfile''
        WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
        WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''FirewallPolicy''
        WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DnsZone''
        WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''RouteTable''
        WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''FrontDoorWafPolicy''
        WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''FrontDoor''
        WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''FrontDoor''
        -- ARM paths (fallback)
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''DeploymentSlot''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''WebApp''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''AppServicePlan''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''FrontDoorWafPolicy''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''FrontDoor''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''NetworkWatcher''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''PrivateEndpoint''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''PublicIpAddress''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''PrivateDnsZone''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''ApplicationGateway''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''LoadBalancer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''NetworkInterface''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''VirtualNetwork''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlDatabase''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''ManagedInstance''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''RecoveryServicesVault''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''BackupVault''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''RestorePointCollection''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''StorageAccount''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''ManagedDisk''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
        WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''FrontDoor''
        WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
        WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''AppService''
        WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''NetworkService''
        ELSE ''Other''
    END AS SubcategoryCode,
    CASE
        -- Display names (primary)
        WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machine''
        WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''App Service deployment slot''
        WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''App Service plan''
        WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''Web app''
        WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''Function app''
        WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''Web app''
        WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SQL database''
        WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''Managed instance''
        WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL server''
        WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''Recovery Services vault''
        WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''Backup vault''
        WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Restore point collection''
        WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Managed disk''
        WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''Storage account''
        WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
        WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''Capacity reservation''
        WHEN norm.ResourceTypeNormalized = ''image'' THEN ''VM image''
        WHEN norm.ResourceTypeNormalized = ''vm image version'' THEN ''VM image version''
        WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
        WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''Private endpoint''
        WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''Public IP address''
        WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''Private DNS zone''
        WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''Public IP prefix''
        WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''Network watcher''
        WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''Virtual network''
        WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''Load balancer''
        WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''Application gateway''
        WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''Network interface''
        WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''Network security group''
        WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NAT gateway''
        WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VPN gateway''
        WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRoute circuit''
        WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''Traffic Manager profile''
        WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
        WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''Firewall policy''
        WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DNS zone''
        WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''Route table''
        WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''Front Door WAF policy''
        WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''Front Door''
        WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''Front Door''
        -- ARM paths (fallback)
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''App Service deployment slot''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Web app''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''App Service plan''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''Front Door WAF policy''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''Front Door''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''Network watcher''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''Private endpoint''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''Public IP address''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''Private DNS zone''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''Application gateway''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''Load balancer''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''Network interface''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''Virtual network''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL database''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''Managed instance''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL server''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Recovery Services vault''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup vault''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Restore point collection''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage account''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Managed disk''
        WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machine''
        WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''Front Door''
        WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
        WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''App Service''
        WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup service''
        WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage service''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network service''
        ELSE ''Other''
    END AS SubcategoryLabel,
    CASE
        WHEN norm.ServiceCategoryNormalized = ''backup''
            OR norm.ServiceNameNormalized LIKE ''%backup%''
            OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
            OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
            OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
            THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
            OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
            OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
            OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
            THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''storage''
            OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
            OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
            OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
            OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
            OR norm.ChargeDescriptionNormalized LIKE ''%io%''
            THEN ''Storage''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
            OR norm.ServiceNameNormalized LIKE ''%licenses%''
            OR norm.ServiceNameNormalized LIKE ''%license%''
            OR norm.ServiceNameNormalized LIKE ''%defender%''
            OR norm.ServiceNameNormalized LIKE ''%windows server%''
            THEN ''License''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
            OR norm.ResourceTypeNormalized = ''virtual machine''
            OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
            OR norm.ResourceTypeNormalized LIKE ''sql server%''
            OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
            OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
            OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
            OR norm.ServiceNameNormalized LIKE ''%sql database%''
            OR norm.ServiceNameNormalized LIKE ''%app service%''
            THEN ''Compute''
        ELSE ''Other''
    END AS CostNatureCode,
    CASE
        WHEN norm.ServiceCategoryNormalized = ''backup''
            OR norm.ServiceNameNormalized LIKE ''%backup%''
            OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
            OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
            OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
            THEN ''Backup''
        WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
            OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
            OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
            OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
            THEN ''Network''
        WHEN norm.ServiceCategoryNormalized = ''storage''
            OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
            OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
            OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
            OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
            OR norm.ChargeDescriptionNormalized LIKE ''%io%''
            THEN ''Storage''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
            OR norm.ServiceNameNormalized LIKE ''%licenses%''
            OR norm.ServiceNameNormalized LIKE ''%license%''
            OR norm.ServiceNameNormalized LIKE ''%defender%''
            OR norm.ServiceNameNormalized LIKE ''%windows server%''
            THEN ''License''
        WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
            OR norm.ResourceTypeNormalized = ''virtual machine''
            OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
            OR norm.ResourceTypeNormalized LIKE ''sql server%''
            OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
            OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
            OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
            OR norm.ServiceNameNormalized LIKE ''%sql database%''
            OR norm.ServiceNameNormalized LIKE ''%app service%''
            THEN ''Compute''
        ELSE ''Other''
    END AS CostNatureLabel
FROM cost.CostFact AS cf
CROSS APPLY (
    SELECT
        LOWER(ISNULL(cf.ResourceType, N'''')) AS ResourceTypeNormalized,
        LOWER(ISNULL(cf.ServiceCategory, N'''')) AS ServiceCategoryNormalized,
        LOWER(ISNULL(cf.ServiceName, N'''')) AS ServiceNameNormalized,
        LOWER(ISNULL(cf.ChargeDescription, N'''')) AS ChargeDescriptionNormalized
) AS norm;
');