import { S3Client,PutObjectCommand,GetObjectCommand,HeadObjectCommand,DeleteObjectCommand } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';

let client;
export function storageReady(){
 return Boolean(process.env.S3_BUCKET&&process.env.S3_ACCESS_KEY_ID&&process.env.S3_SECRET_ACCESS_KEY&&process.env.S3_REGION);
}
export function storageBucket(){return process.env.S3_BUCKET;}
function s3(){
 if(!storageReady())throw new Error('STORAGE_NOT_CONFIGURED');
 if(!client)client=new S3Client({
  region:process.env.S3_REGION,
  endpoint:process.env.S3_ENDPOINT||undefined,
  forcePathStyle:process.env.S3_FORCE_PATH_STYLE==='true',
  credentials:{accessKeyId:process.env.S3_ACCESS_KEY_ID,secretAccessKey:process.env.S3_SECRET_ACCESS_KEY}
 });
 return client;
}
export async function createUploadUrl(key,mimeType,sizeBytes){
 const command=new PutObjectCommand({Bucket:storageBucket(),Key:key,ContentType:mimeType,ContentLength:sizeBytes,ServerSideEncryption:'AES256'});
 return getSignedUrl(s3(),command,{expiresIn:300});
}
export async function verifyUploadedObject(key){
 const result=await s3().send(new HeadObjectCommand({Bucket:storageBucket(),Key:key}));
 return{sizeBytes:Number(result.ContentLength||0),mimeType:result.ContentType||''};
}
export async function createDownloadUrl(key){
 return getSignedUrl(s3(),new GetObjectCommand({Bucket:storageBucket(),Key:key}),{expiresIn:120});
}
export async function deleteStoredObject(key){
 await s3().send(new DeleteObjectCommand({Bucket:storageBucket(),Key:key}));
}
