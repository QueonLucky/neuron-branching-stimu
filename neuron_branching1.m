% 创建网格数据
[x,y] = meshgrid(-20:0.2:20);
frames = 50;  % 动画总帧数

% 创建视频写入对象
videoFile = 'optimized_axon_morphology.avi';
writerObj = VideoWriter(videoFile, 'MPEG-4');
writerObj.FrameRate = 15;
open(writerObj);

% 预计算随机种子序列
rng(42);
noise_seeds = rand(frames, 5);  % 为每帧生成随机种子

% 球体参数
sphere_radius = 0.6;
sphere_center = [0, 0, -20];  % 球体位置略微下移

% 细丝参数
max_segments = 800;   % 增加分段数以获得更平滑的曲线
base_width = 0.9;    % 根部宽度
tip_width = 0.01;    % 尖端宽度
smoothness = 100;     % 更高的平滑度参数

% 距离变化参数
min_distance = 0.8;  % 丝状体与球体的最小距离
max_distance = 15.0;  % 丝状体与球体的最大距离

% 生成动画帧
for j = 1:frames
    % 计算时间相位
    phase = 2*pi * j/frames;
    
    % 1. 生成不规则律动膜（顶膜）
    noise = 0;
    for k = 1:5
        freq = 2^k;
        amp = 0.6/k;  % 增加膜的波动幅度
        noise = noise + amp * sin(freq*x + noise_seeds(j,k)*100) .* sin(freq*y + noise_seeds(j,k)*200);
    end
    
    % 膜的高度变化
    membrane_height = 2 + 0.7*sin(phase) + 0.4*noise;  % 增加垂直波动
    
    % 2. 绘制黑色不规则律动膜
    figure('Visible', 'off');
    surf(x, y, membrane_height, 'FaceColor', [0 0 0], 'EdgeColor', 'none', 'FaceAlpha', 0.7);
    hold on;
    
    % 3. 生成单条细丝的路径（从膜中心开始）
    start_x = 0;
    start_y = 0;
    start_z = interp2(x, y, membrane_height, start_x, start_y);
    
    % 计算细丝各分段位置
    filament_x = zeros(max_segments, 1);
    filament_y = zeros(max_segments, 1);
    filament_z = zeros(max_segments, 1);
    
    filament_x(1) = start_x;
    filament_y(1) = start_y;
    filament_z(1) = start_z;
    
    % 动态调整丝状体与球体的距离
    distance_factor = max_distance - (max_distance - min_distance) * (sin(phase) + 1)/2;
    
    % 生成细丝路径（更平滑的曲线，总体向下并逐渐接近球体）
    for s = 2:max_segments
        % 归一化分段位置（0到1）
        t = (s-1) / (max_segments-1);
        
        % 横向随机偏移（使用更平滑的随机函数）
        dx = 0.25 * (1 - t)^1.5 * sin(6*t + phase) * randn;
        dy = 0.25 * (1 - t)^1.5 * cos(6*t + phase) * randn;
        
        % 纵向位移（向下，使用非线性函数使末端更细）
        % 修改z方向位移函数，使细丝末端更接近球体
        target_z = sphere_center(3) + sphere_radius + distance_factor;
        current_z = start_z - (start_z - target_z) * t^0.7;  % 使用幂函数控制接近速度
        dz = current_z - filament_z(s-1);
        
        % 添加时间波动
        time_wave = 0.08 * sin(phase + t*7);
        dx = dx + time_wave;
        dy = dy + time_wave;
        
        filament_x(s) = filament_x(s-1) + dx;
        filament_y(s) = filament_y(s-1) + dy;
        filament_z(s) = filament_z(s-1) + dz;
    end
    
    % 4. 绘制黑色光滑细丝（改进表面质量）
    for s = 1:max_segments-1
        % 创建线段
        x_line = [filament_x(s), filament_x(s+1)];
        y_line = [filament_y(s), filament_y(s+1)];
        z_line = [filament_z(s), filament_z(s+1)];
        
        % 计算当前位置的宽度（使用非线性插值使过渡更自然）
        width_factor = (1 - t^0.5);  % 使用平方根函数使根部变宽更明显
        current_width = base_width * width_factor + tip_width * (1 - width_factor);
        
        % 使用cylinder函数创建管道
        [X, Y, Z] = cylinder(current_width, smoothness);
        
        % 计算线段方向
        dir_x = x_line(2) - x_line(1);
        dir_y = y_line(2) - y_line(1);
        dir_z = z_line(2) - z_line(1);
        length = sqrt(dir_x^2 + dir_y^2 + dir_z^2);
        
        % 如果线段长度不为零，旋转圆柱体使其与线段方向一致
        if length > 0
            % 计算旋转矩阵
            v = [dir_x/length, dir_y/length, dir_z/length];
            k = cross([0 0 1], v);
            k_norm = norm(k);
            
            if k_norm > 1e-10
                % 计算旋转矩阵
                K = [0 -k(3) k(2); k(3) 0 -k(1); -k(2) k(1) 0];
                R = eye(3) + K + K*K*(1-cos(acos(v(3))))/(k_norm^2);
                
                % 应用旋转
                for i = 1:size(X, 1)
                    for j = 1:size(X, 2)
                        point = R * [X(i,j); Y(i,j); Z(i,j)];
                        X(i,j) = point(1);
                        Y(i,j) = point(2);
                        Z(i,j) = point(3);
                    end
                end
            end
        end
        
        % 平移圆柱体到线段位置
        X = X + x_line(1);
        Y = Y + y_line(1);
        Z = Z + z_line(1);
        
        % 绘制管道（使用更高的透明度和环境光照效果）
        surf(X, Y, Z, 'FaceColor', [0 0 0], 'EdgeColor', 'none', 'FaceAlpha', 0.98);
    end
    
    % 5. 绘制逐渐变亮的小球体
    [sx, sy, sz] = sphere(30);  % 增加球体平滑度
    
    % 球体亮度随时间变化（确保颜色值在有效范围内）
    brightness = max(0, min(1, 0.3 + 0.7 * sin(phase)));  % 限制在[0,1]范围内
    sphere_color = [brightness brightness brightness];
    
    % 绘制球体
    surf(sphere_radius*sx + sphere_center(1), ...
         sphere_radius*sy + sphere_center(2), ...
         sphere_radius*sz + sphere_center(3), ...
         'FaceColor', sphere_color, ...
         'EdgeColor', 'none', ...
         'SpecularStrength', 0.8, ...  % 增加镜面反射
         'SpecularExponent', 50);     % 增加高光聚焦度
    
    % 6. 设置视角和光照（兼容所有MATLAB版本）
    axis([-10 10 -10 10 -8 5]);
    view(35, 30);
    lighting phong;  % 使用更高级的光照模型
    
   
        % 旧版本MATLAB不支持带强度参数的camlight
        camlight('right');  % 添加右侧光源
        camlight('left');   % 添加左侧光源
 
    % 7. 捕获当前帧并写入视频
    frame = getframe(gcf);
    writeVideo(writerObj, frame);
    close(gcf);
    
    % 显示进度
    fprintf('处理帧 %d/%d\r', j, frames);
end

close(writerObj);
fprintf('视频已成功导出至: %s\n', fullfile(pwd, videoFile));