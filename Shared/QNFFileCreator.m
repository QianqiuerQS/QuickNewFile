#import "QNFFileCreator.h"
#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

NSString *const QNFFileCreatorErrorDomain = @"local.quicknewfile.filecreator";

static NSError *QNFMakeError(QNFFileCreatorErrorCode code, NSString *message, NSInteger posixErr) {
    NSMutableDictionary *info = [NSMutableDictionary dictionaryWithObject:message forKey:NSLocalizedDescriptionKey];
    if (posixErr != 0) {
        info[@"POSIXErrno"] = @(posixErr);
    }
    return [NSError errorWithDomain:QNFFileCreatorErrorDomain code:code userInfo:info];
}

static NSData *QNFResolveTemplateData(QNFTemplate * _Nullable tpl, NSURL * _Nullable templatesDir) {
    if (!tpl) {
        return [NSData data];
    }
    if (tpl.templateFileName.length > 0) {
        if (templatesDir != nil) {
            NSURL *srcURL = [templatesDir URLByAppendingPathComponent:tpl.templateFileName isDirectory:NO];
            NSData *fileData = [NSData dataWithContentsOfURL:srcURL];
            if (fileData != nil) {
                return fileData;
            }
        }
        NSURL *bundleRes = [[NSBundle mainBundle] resourceURL];
        if (bundleRes != nil) {
            NSURL *bundledURL = [[bundleRes URLByAppendingPathComponent:@"Templates" isDirectory:YES]
                                 URLByAppendingPathComponent:tpl.templateFileName isDirectory:NO];
            NSData *bundledData = [NSData dataWithContentsOfURL:bundledURL];
            if (bundledData != nil) {
                return bundledData;
            }
        }
    }
    if (tpl.content.length > 0) {
        return [tpl.content dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data];
    }
    return [NSData data];
}

static BOOL QNFWriteAllBytes(int fd, NSData *data) {
    const uint8_t *bytes = (const uint8_t *)data.bytes;
    NSUInteger remaining = data.length;
    while (remaining > 0) {
        ssize_t written = write(fd, bytes, remaining);
        if (written < 0) {
            if (errno == EINTR) {
                continue;
            }
            return NO;
        }
        bytes += written;
        remaining -= (NSUInteger)written;
    }
    return YES;
}

static BOOL QNFEnsureDirectory(NSURL *directoryURL, NSError **error) {
    if (!directoryURL || !directoryURL.isFileURL) {
        if (error) {
            *error = QNFMakeError(QNFFileCreatorErrorInvalidDirectory, @"目标路径不是有效的本地文件夹。", 0);
        }
        return NO;
    }
    BOOL isDir = NO;
    if (![[NSFileManager defaultManager] fileExistsAtPath:directoryURL.path isDirectory:&isDir] || !isDir) {
        if (error) {
            *error = QNFMakeError(QNFFileCreatorErrorInvalidDirectory, @"目标文件夹不存在。", ENOENT);
        }
        return NO;
    }
    return YES;
}

@implementation QNFFileCreator

+ (BOOL)validateFileName:(NSString *)rawName
             cleanedName:(NSString **)cleanedName
                   error:(NSError **)error {
    NSString *trimmed = [rawName stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    NSString *trimmedSpaces = [trimmed stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (trimmedSpaces.length == 0) {
        if (error) {
            *error = QNFMakeError(QNFFileCreatorErrorInvalidName, @"文件名不能为空。", 0);
        }
        return NO;
    }
    if ([trimmedSpaces isEqualToString:@"."] || [trimmedSpaces isEqualToString:@".."]) {
        if (error) {
            *error = QNFMakeError(QNFFileCreatorErrorInvalidName, @"文件名不能为 . 或 ..。", 0);
        }
        return NO;
    }
    if ([trimmed containsString:@"/"] || [trimmed containsString:@":"]) {
        if (error) {
            *error = QNFMakeError(QNFFileCreatorErrorInvalidName, @"文件名不能包含 / 或 : 字符。", 0);
        }
        return NO;
    }
    if (cleanedName) {
        *cleanedName = trimmed;
    }
    return YES;
}

+ (nullable NSURL *)atomicCreateAtURL:(NSURL *)targetURL
                                 data:(NSData *)data
                           executable:(BOOL)executable
                                error:(NSError **)error {
    mode_t mode = executable ? 0755 : 0644;
    const char *path = targetURL.fileSystemRepresentation;
    int fd = open(path, O_WRONLY | O_CREAT | O_EXCL, mode);
    if (fd < 0) {
        int savedErr = errno;
        if (savedErr == EEXIST) {
            if (error) {
                *error = QNFMakeError(QNFFileCreatorErrorAlreadyExists,
                                      [NSString stringWithFormat:@"“%@”已存在，请换一个名称。", targetURL.lastPathComponent],
                                      EEXIST);
            }
            return nil;
        }
        if (error) {
            NSString *msg = (savedErr == EACCES || savedErr == EPERM)
                ? @"没有写入该文件夹的权限（请检查系统隐私与安全性权限）。"
                : [NSString stringWithFormat:@"创建文件失败：%s", strerror(savedErr)];
            *error = QNFMakeError(QNFFileCreatorErrorIOFailed, msg, savedErr);
        }
        return nil;
    }

    BOOL ok = QNFWriteAllBytes(fd, data);
    int writeErr = ok ? 0 : errno;
    if (ok && executable) {
        fchmod(fd, 0755);
    }
    close(fd);

    if (!ok) {
        unlink(path);
        if (error) {
            *error = QNFMakeError(QNFFileCreatorErrorIOFailed,
                                  [NSString stringWithFormat:@"写入文件内容失败：%s", strerror(writeErr)],
                                  writeErr);
        }
        return nil;
    }
    return targetURL;
}

+ (NSString *)suggestedUniqueFileNameWithStem:(NSString *)stem
                                    extension:(nullable NSString *)ext
                                  inDirectory:(NSURL *)directoryURL {
    NSString *safeStem = stem.length > 0 ? stem : @"未命名";
    NSString *cleanExt = [QNFConfig normalizedExtension:ext ?: @""];
    NSFileManager *fm = [NSFileManager defaultManager];

    for (NSUInteger idx = 1; idx <= 999; idx++) {
        NSString *base = (idx == 1) ? safeStem : [NSString stringWithFormat:@"%@ %lu", safeStem, (unsigned long)idx];
        NSString *name = cleanExt.length > 0 ? [NSString stringWithFormat:@"%@.%@", base, cleanExt] : base;
        NSURL *candidate = [directoryURL URLByAppendingPathComponent:name isDirectory:NO];
        if (![fm fileExistsAtPath:candidate.path]) {
            return name;
        }
    }
    return cleanExt.length > 0 ? [NSString stringWithFormat:@"%@.%@", safeStem, cleanExt] : safeStem;
}

+ (nullable NSURL *)createUniqueFileFromTemplate:(QNFTemplate *)tpl
                                     inDirectory:(NSURL *)directoryURL
                                    templatesDir:(nullable NSURL *)templatesDir
                                           error:(NSError **)error {
    if (!QNFEnsureDirectory(directoryURL, error)) {
        return nil;
    }
    NSString *stem = tpl.defaultStem.length > 0 ? tpl.defaultStem : @"未命名";
    NSString *ext = [QNFConfig normalizedExtension:tpl.ext ?: @""];
    NSData *data = QNFResolveTemplateData(tpl, templatesDir);

    for (NSUInteger idx = 1; idx <= 999; idx++) {
        NSString *base = (idx == 1) ? stem : [NSString stringWithFormat:@"%@ %lu", stem, (unsigned long)idx];
        NSString *name = ext.length > 0 ? [NSString stringWithFormat:@"%@.%@", base, ext] : base;
        NSURL *candidate = [directoryURL URLByAppendingPathComponent:name isDirectory:NO];

        NSError *attemptErr = nil;
        NSURL *created = [self atomicCreateAtURL:candidate data:data executable:tpl.executable error:&attemptErr];
        if (created) {
            return created;
        }
        if (attemptErr.code != QNFFileCreatorErrorAlreadyExists) {
            if (error) {
                *error = attemptErr;
            }
            return nil;
        }
    }

    if (error) {
        *error = QNFMakeError(QNFFileCreatorErrorIOFailed, @"同名文件过多，无法生成唯一文件名。", EEXIST);
    }
    return nil;
}

+ (nullable NSURL *)createFileNamed:(NSString *)fileName
                        inDirectory:(NSURL *)directoryURL
                       withTemplate:(nullable QNFTemplate *)tpl
                       templatesDir:(nullable NSURL *)templatesDir
                              error:(NSError **)error {
    if (!QNFEnsureDirectory(directoryURL, error)) {
        return nil;
    }
    NSString *cleaned = nil;
    if (![self validateFileName:fileName cleanedName:&cleaned error:error]) {
        return nil;
    }
    NSURL *target = [directoryURL URLByAppendingPathComponent:cleaned isDirectory:NO];
    NSData *data = QNFResolveTemplateData(tpl, templatesDir);
    BOOL isExec = tpl ? tpl.executable : [[cleaned.pathExtension lowercaseString] isEqualToString:@"sh"];
    return [self atomicCreateAtURL:target data:data executable:isExec error:error];
}

@end
