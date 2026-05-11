function [Data, Mar] = LYLB_TTTR(str)
    fid = fopen(str, 'r');
    % 读取数据 (这里其实也可以加一个小优化：'uint8=>double' 明确转换)
    dat = fread(fid, [4, Inf], 'uint8=>double')';
    fclose(fid);
    
    if isempty(dat)
        Data = []; Mar = [];
        return;
    end
    
    % 检查文件头判断模式 (用 isequal 更安全，防止维度问题)
    if isequal(dat(1,:), [235 144 183 19]) % T3 mode
        
        Data = [bitand(bitshift(dat(:,1),-7),1), ...
                bitand(bitshift(dat(:,1),-1),63), ...
                (bitshift(bitand(dat(:,3),3),8) + dat(:,4)), ...
                (bitshift(bitand(dat(:,1),1),14) + bitshift(dat(:,2),6) + bitshift(dat(:,3),-2))];
         
        % ==================== 🚀 核心向量化加速区 ====================
        % 1. 找到所有溢出行的逻辑索引 (1为溢出，0为正常)
        is_overflow = (Data(:,2) == 63); 
        % 2. 累计溢出次数，并乘以单次补偿值 1024
        correction_array = cumsum(is_overflow) * 1024; 
        % 3. 直接一次性将矩阵相加
        Data(:,3) = Data(:,3) + correction_array;
        % =============================================================
        
        id = (Data(:,1) == 1); 
        Mar = Data(id, 2:2:4);
        
    else % T2 mode
        
        Data = [bitand(bitshift(dat(:,1),-7),1), ...
                bitand(bitshift(dat(:,1),-1),63), ...
                (bitshift(bitand(dat(:,1),1),24) + bitshift(dat(:,2),16) + bitshift(dat(:,3),8) + dat(:,4))];
        
        % ==================== 🚀 核心向量化加速区 ====================
        is_overflow = (Data(:,2) == 63);
        overflow_step = bitshift(1,25) + 1; % T2 的固定步进 (33554433)
        correction_array = cumsum(is_overflow) * overflow_step;
        Data(:,3) = Data(:,3) + correction_array;
        % =============================================================
        
        id = (Data(:,1) == 1);
        Mar = Data(id, 2:3);
        try
            d = (Mar(:,1) <= 4);
            Mar = Mar(d, 2);
        catch
        end
    end
    
    % 最后滤除标记，只保留光子
    id = (Data(:,1) == 0); 
    Data = Data(id, 2:end);
end