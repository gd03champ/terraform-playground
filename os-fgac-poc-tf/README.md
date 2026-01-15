# OpenSearch FGAC Migration POC


This POC has **three independent environments**:

| POC       | Purpose                                               |
| --------- | ----------------------------------------------------- |
| **POC-A** | Current state (open, network trust)                        |
| **POC-B** | Master IAM user with client role binding (FGAC + IAM) |
| **POC-C** | Client as master (FGAC + Client IAM)                  |

# Current state (open, network trust)

- This setup resembles the current state of opensearch access
- Basically the access is via network level trust. Meaning, any service inside the same vpc as the domain call curl it's endpoint 

Terraform reference -> 

- Here the terraform sets up 
	- A VPC network with private and public subnet with nat and igw (For SSM to work with ec2 client)
	- An opensearch domain with open access, w/o fgac
	- An ec2 instance 
		- The ec2 instance here doesn't have explicit policy for ES

Post spinning up infra,

When trying to curl the domain from ec2, without any auth like 
- Request SignV4 signing,
- No IAM policies for client
the curl just works 

```bash
[root@ip-10-0-1-164 ~]# curl https://vpc-poc-open-domain-jgujfpror34fazzkig35fep27e.ap-south-1.es.amazonaws.com/_cluster/health
{"cluster_name":"987654321123:poc-open-domain","status":"green","timed_out":false,"number_of_nodes":1,"number_of_data_nodes":1,"discovered_master":true,"discovered_cluster_manager":true,"active_primary_shards":12,"active_shards":12,"relocating_shards":0,"initializing_shards":0,"unassigned_shards":0,"delayed_unassigned_shards":0,"number_of_pending_tasks":0,"number_of_in_flight_fetch":0,"task_max_waiting_in_queue_millis":0,"active_shards_percent_as_number":100.0}
```

Validating, without fgac it's just network level trust


# Master IAM User with Client Role Binding

This setup is the ideal text book case of setting up opensearch in production. In a nutshell, opensearch domain is created with master IAM user. This master IAM user takes care of client (service) IAM role binding to backend user. 

Terraform pointer -> 

- Here terraform creates
	- Same VPC network setup as before 
	- A client IAM role with ES access policies (used by ec2 instance, ideally by services)
	- A master IAM role with ES access polcies (Used in opensearch as fgac master user)
	- An opensearch domain with fgac enabled - with master IAM role as master user
	- An ec2 instance - the client IAM role is attached to this

Post spinning up infra,

### 1. Curling the domain from ec2 without SignV4 sign or IAM role binding 

```bash
[root@ip-10-1-1-95 bin]# curl  https://vpc-poc-fgac-domain-shtup7d22ysocscokpszp2yxaq.ap-south-1.es.amazonaws.com/_cluster/health
Authentication finally failed
```

- Authentication finally failed
- This confirms network level trust is denied post enabling fgac 

### 2. Curling the domain with Signv6 signing request with client role 

```bash
[root@ip-10-1-1-95 bin]# aws sts get-caller-identity
{
    "UserId": "AROA6H37YGCATE546GQUD:i-0c3982ffc3c1e4111",
    "Account": "987654321123",
    "Arn": "arn:aws:sts::987654321123:assumed-role/poc-opensearch-client-role/i-0c3982ffc3c1e4111"
}
[root@ip-10-1-1-95 bin]# awscurl --service es --region ap-south-1   https://vpc-poc-fgac-domain-shtup7d22ysocscokpszp2yxaq.ap-south-1.es.amazonaws.com/_cluster/health
{"error":{"root_cause":[{"type":"security_exception","reason":"no permissions for [cluster:monitor/health] and User [name=arn:aws:iam::987654321123:role/poc-opensearch-client-role, backend_roles=[arn:aws:iam::987654321123:role/poc-opensearch-client-role], requestedTenant=null]"}],"type":"security_exception","reason":"no permissions for [cluster:monitor/health] and User [name=arn:aws:iam::987654321123:role/poc-opensearch-client-role, backend_roles=[arn:aws:iam::987654321123:role/poc-opensearch-client-role], requestedTenant=null]"},"status":403}
```

- 403 security_exception
- Confirms signing request with IAM role having ES policies alone aren't enough 
- That IAM role should have backend user role mapped in the domain

### 3. Backend role mapping with client IAM - mapped by master

>Here the master user should ideally be assumed by CI/CD pipelines that's creating the opensearch and services 

This is the goal system. For opensearch access to work, the request should have 
- client having network level access (obviously)
- requests from client are signed with Signv6 (with client's role)
- the client's role having ES access policies 
- client's IAM role is mapped to backend user in opensearch

If client role will get access to domain only after role mapping, who will actually do the role mapping ? That's where master IAM user comes in. ``

First master IAM user (wherever it's assumed), should create a role mapping with opensearch backend and client's IAM role. As only master user can provide and manage access for the domain

- to get creds to assume admin role

```bash
 aws sts assume-role \
        --role-arn arn:aws:iam::987654321123:role/poc-opensearch-admin-role \
        --role-session-name opensearch-admin
```


- checking access with masyer IAM role

```bash
[root@ip-10-1-1-95 bin]# aws sts get-caller-identity
{
    "UserId": "AROA6H37YGCA7QXBPRAUB:opensearch-admin",
    "Account": "987654321123",
    "Arn": "arn:aws:sts::987654321123:assumed-role/poc-opensearch-admin-role/opensearch-admin"
}
[root@ip-10-1-1-95 bin]# awscurl --service es --region ap-south-1   https://vpc-poc-fgac-domain-shtup7d22ysocscokpszp2yxaq.ap-south-1.es.amazonaws.com/_cluster/health
{"cluster_name":"987654321123:poc-fgac-domain","status":"green","timed_out":false,"number_of_nodes":1,"number_of_data_nodes":1,"discovered_master":true,"discovered_cluster_manager":true,"active_primary_shards":13,"active_shards":13,"relocating_shards":0,"initializing_shards":0,"unassigned_shards":0,"delayed_unassigned_shards":0,"number_of_pending_tasks":0,"number_of_in_flight_fetch":0,"task_max_waiting_in_queue_millis":0,"active_shards_percent_as_number":100.0}
```


- master user performing role mapping as described above 

```bash
[root@ip-10-1-1-95 bin]# awscurl --service es --region ap-south-1 \
  -X PUT https://vpc-poc-fgac-domain-shtup7d22ysocscokpszp2yxaq.ap-south-1.es.amazonaws.com/_plugins/_security/api/rolesmapping/all_access \
  -H "Content-Type: application/json" \
  -d '{
    "backend_roles": [
      "arn:aws:iam::987654321123:role/poc-opensearch-client-role"
    ]
  }'
{"status":"OK","message":"'all_access' updated."}
```

status OK, mapping updated. Now the assumption is, having all boxes ticked, client should be able to access the domain

- final test from client to domain

```bash
[root@ip-10-1-1-95 bin]# aws sts get-caller-identity
{
    "UserId": "AROA6H37YGCATE546GQUD:i-0c3982ffc3c1e4111",
    "Account": "987654321123",
    "Arn": "arn:aws:sts::987654321123:assumed-role/poc-opensearch-client-role/i-0c3982ffc3c1e4111"
}
[root@ip-10-1-1-95 bin]# awscurl --service es --region ap-south-1   https://vpc-poc-fgac-domain-shtup7d22ysocscokpszp2yxaq.ap-south-1.es.amazonaws.com/_cluster/health
{"cluster_name":"987654321123:poc-fgac-domain","status":"green","timed_out":false,"number_of_nodes":1,"number_of_data_nodes":1,"discovered_master":true,"discovered_cluster_manager":true,"active_primary_shards":13,"active_shards":13,"relocating_shards":0,"initializing_shards":0,"unassigned_shards":0,"delayed_unassigned_shards":0,"number_of_pending_tasks":0,"number_of_in_flight_fetch":0,"task_max_waiting_in_queue_millis":0,"active_shards_percent_as_number":100.0}
```

Success. Now the client is able to access openearch domain with fgac enabled ✅

### What extra from POC-A we've done here to enable fgac access ?

On comparing from POC-A, the changes required are
1.  A master user IAM role (which pipelines will assume for creating opensearch with fgac and to do role mapping)
2. Client's IAM role now should have ES policies 
3. Client should sign it's request to domain with Signv6




# Client as master w/o role binding

Having above 2 POCs, the main question would be, if master user can directly have full access to cluster, why not make client IAM role as master IAM user in domain fgac and skip role binding ?

Yes. this is possible and would work. But still, 
- The client's IAM role should still have ES permissions
- Client service should still sign their requests with Signv6

> [!info] **POC-B is the textbook way but this approach is still possible.** 

This way we eliminate role binding but the cost of eliminating this is 
- Only one service can have access to opensearch cluster
	- Currently there are instances of different services using their own indexes in a single cluster
- CI/CD pipelines itself cannot create kibana user credentials for service owners to access as the pipeline would require to assume role of the service itself to do this in this case 

Terraform pointer ->

The terraforms creates everything as POC-B except master IAM role as we use client IAM role as master user in opensearch fgac. This is is the only different 

Post spinning infra up,

- On testing, client is out of box able to access the domain without role mapping 

```bash
[root@ip-10-1-1-95 bin]# aws sts get-caller-identity
{
    "UserId": "AROA6H37YGCATE546GQUD:i-0c3982ffc3c1e4111",
    "Account": "987654321123",
    "Arn": "arn:aws:sts::987654321123:assumed-role/poc-opensearch-client-role/i-0c3982ffc3c1e4111"
}
[root@ip-10-1-1-95 bin]# awscurl --service es --region ap-south-1   https://vpc-poc-fgac-domain-shtup7d22ysocscokpszp2yxaq.ap-south-1.es.amazonaws.com/_cluster/health
{"cluster_name":"987654321123:poc-fgac-domain","status":"green","timed_out":false,"number_of_nodes":1,"number_of_data_nodes":1,"discovered_master":true,"discovered_cluster_manager":true,"active_primary_shards":13,"active_shards":13,"relocating_shards":0,"initializing_shards":0,"unassigned_shards":0,"delayed_unassigned_shards":0,"number_of_pending_tasks":0,"number_of_in_flight_fetch":0,"task_max_waiting_in_queue_millis":0,"active_shards_percent_as_number":100.0}
```

> As mentioned, ES policy and Signv6 is still required

---
