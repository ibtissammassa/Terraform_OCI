# store my app's jar in oracle object storage
data "oci_objectstorage_namespace" "ns" {
  compartment_id = var.compartment_ocid
}

resource "oci_objectstorage_bucket" "app_bucket" {
  compartment_id = var.compartment_ocid
  name           = "my-app-bucket"
  namespace      = data.oci_objectstorage_namespace.ns.namespace
  storage_tier   = "Standard"
}

resource "oci_objectstorage_object" "app_jar" {
  bucket        = oci_objectstorage_bucket.app_bucket.name
  namespace     = data.oci_objectstorage_namespace.ns.namespace
  object          = "myapp.jar"
  source        = "terraform_oci-0.0.1-SNAPSHOT.jar"      
  content_type  = "application/java-archive"
}

# create a vm
    # get availability domains
data "oci_identity_availability_domains" "ads" {
  compartment_id = var.compartment_ocid
}

    # VCN and subnet
resource "oci_core_vcn" "vcn" {
  compartment_id = var.compartment_ocid
  display_name   = "tf-vcn"
  cidr_block     = "10.0.0.0/16"
}

    # subnet
resource "oci_core_subnet" "subnet" {
  compartment_id      = var.compartment_ocid
  vcn_id              = oci_core_vcn.vcn.id
  display_name        = "tf-subnet"
  cidr_block          = "10.0.1.0/24"
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
}

    # vm
resource "oci_core_instance" "vm" {
    compartment_id      = var.compartment_ocid
    availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
    display_name        = "tf-demo-vm"
    shape               = "VM.Standard.E2.1.Micro"
    create_vnic_details {
        subnet_id        = oci_core_subnet.subnet.id
        assign_public_ip = true
    }
    source_details {
        source_type = "image"
        source_id   = var.image_ocid    
    }
     metadata = {
        ssh_authorized_keys = var.ssh_public_key
        user_data = base64encode(<<EOF
#!/bin/bash
sudo yum -y install java-11-openjdk
cd /home/opc
wget --retry-connrefused --waitretry=1 --read-timeout=20 --timeout=15 -t 0 "https://objectstorage.${var.region}.oraclecloud.com/n/${data.oci_objectstorage_namespace.ns.namespace}/b/${oci_objectstorage_bucket.app_bucket.name}/o/myapp.jar" -O myapp.jar
nohup java -jar myapp.jar > myapp.log 2>&1 &
chown opc:opc myapp.jar myapp.log
EOF
    )
  }

}