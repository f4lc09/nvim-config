### apis.yaml to go model
    - Name: (\w+)\n.+Type: '*(.+\w)\'*\n.+Tag: '*(.+\")'*/\1 \2 `\3`
### go model to apis.yaml
    \t+(\w+) +((\**int64)|(\**string)|(\**bool)) +`(.+)`/- Name: \1\r  Type: \2\r  Tag: \6
### strip local wbwh path to configs
    \/home\/falcon\/go\/src\/gitlab\.wildberries\.ru\/wbwh\/.+configs\//

